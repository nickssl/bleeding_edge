;+
; File:
;     spd_geopack_ta15_field.pro
;
; Purpose:
;     TA15 external field model (Tsyganenko and Andreeva, 2015), variants B
;     and N. The public entry point is spd_geopack_ta15_field at the end of
;     this file; everything above it is an internal helper.
;
; Correspondence with the authors' Fortran (TA_2015_B.for, TA_2015_N.for):
;     The port reformulates several Fortran routines (for example the tilt
;     deformation DEFORM_XZ_YZ is applied through a numerical Jacobian of the
;     coordinate map instead of the analytic derivatives), and agrees with
;     the Fortran compiled in double precision to about 1e-9 of |B| inside
;     the magnetosphere. One coefficient was corrected to the Fortran DATA
;     statements: A4 of the softened-loop polynomial (TAIL15_UNSHIELDED,
;     SPREAD_LOOP_B), see spd_geopack_ta15_tables. The coefficients of the
;     driver fits are written in the Fortran without a D exponent (single
;     precision constants); the port uses them as double precision values,
;     which differs from the Fortran as compiled by up to about 1e-5 of |B|.
;
; Implementation notes (performance):
;     The model is evaluated in two stages.
;
;     1. Setup (spd_geopack_ta15_setup): every quantity that depends only on
;        the parameter row (Pdyn, IMF By, IMF Bz, coupling index) and the
;        dipole tilt: the 23 driver-fitted source parameters, the fitted
;        amplitudes and wave numbers of all shielding expansions, the tail
;        loop amplitudes, the warping coefficients and the Region 1 wire
;        geometry.
;     2. Evaluation (spd_geopack_ta15_eval): the position-dependent work,
;        vectorized over NC >= 2 points: per-point quantities are [NC]
;        vectors and per-term quantities are [NC, nterms] arrays. Points are
;        processed in chunks; for one parameter row the per-term vectors
;        are expanded to [chunk, nterms] once per call
;        (spd_geopack_ta15_expand).
;
;     One point with one parameter row (field-line tracing) uses separate
;     one-point routines (spd_geopack_ta15_setup1, spd_geopack_ta15_eval1
;     and their helpers, see "One-point evaluation" below): the same
;     operations on scalars, with the setup cached in common blocks while
;     the parameter row and tilt are unchanged.
;
;     Bitwise identity with the original point-by-point code is preserved:
;     every expression keeps its operand order and association, sums over
;     terms keep TOTAL (sequential) or an explicit sequential sum, and the
;     original vector # matrix products are reproduced with the same IDL
;     kernel (see spd_geopack_ta15_rowdot and spd_geopack_ta15_rowmv).
;     Work that the original code repeated with identical inputs is done
;     once: the tilt-warping map is shared by the three warped sources, the
;     dayside ring compression map is shared by the three partial ring
;     current modes, and the meridional profiles of the noon-midnight mode
;     are reused for the dawn-dusk mode (same radius and colatitude).
;-

;+
; Function:
;     spd_geopack_ta15_rowdot
;
; Purpose:
;     Row-wise vector # matrix product: row k of the result equals, bit for
;     bit, reform(d[k, *]) # mat.
;
; Notes:
;     IDL's vector # matrix product is not a plain sequential sum (for four
;     or more terms it accumulates even and odd terms separately with fused
;     multiply-adds), and a batched [m, K] # [K, J] product uses yet another
;     kernel. The product is symmetric in its two vectors, so each column j
;     is computed as mat[*, j] # transpose(d), which runs the same
;     vector # matrix kernel with the roles of the two vectors swapped.
;     Columns are processed in blocks of at most 1024 rows to stay below the
;     size at which IDL switches to a multithreaded kernel.
;
; Inputs:
;     d: [m, K] array (m >= 2) or a K-vector (m = 1).
;     mat: [K, J] array.
;
; Returns:
;     [m, J] array, or a J-vector when m = 1.
;-

function spd_geopack_ta15_rowdot, d, mat
  compile_opt idl2
  if size(d, /n_dimensions) le 1 || (size(d, /dimensions))[0] eq 1 then $
    return, reform(reform(d, n_elements(d)) # mat)
  dims = size(d, /dimensions)
  m = dims[0]
  nj = (size(mat, /dimensions))[1]
  dt = transpose(d)
  out = dblarr(m, nj)
  for c0 = 0L, m-1L, 1024L do begin
    c1 = (c0 + 1023L) < (m-1L)
    if c1 eq c0 then begin
      ; A single remaining row: use the original form.
      out[c0, *] = reform(dt[*, c0]) # mat
    endif else begin
      block = dt[*, c0:c1]
      for j = 0L, nj-1L do out[c0:c1, j] = reform(mat[*, j]) # block
    endelse
  endfor
  return, out
end

;+
; Function:
;     spd_geopack_ta15_rowmv
;
; Purpose:
;     Row-wise matrix # vector product: row k of the result equals, bit for
;     bit, mat # reform(d[k, *]) (a sequential fused multiply-add sum).
;     Rows are processed in blocks of 32, for which [rows, K] # vector uses
;     the same kernel as the single-row product.
;
; Inputs:
;     mat: [I, K] array. d: [m, K] array (m >= 2) or a K-vector (m = 1).
;
; Returns:
;     [m, I] array, or an I-vector when m = 1.
;-

function spd_geopack_ta15_rowmv, mat, d
  compile_opt idl2
  if size(d, /n_dimensions) le 1 || (size(d, /dimensions))[0] eq 1 then $
    return, reform(mat # reform(d, n_elements(d)))
  m = (size(d, /dimensions))[0]
  ni = (size(mat, /dimensions))[0]
  out = dblarr(m, ni)
  for c0 = 0L, m-1L, 32L do begin
    c1 = (c0 + 31L) < (m-1L)
    for i = 0L, ni-1L do out[c0:c1, i] = d[c0:c1, *] # reform(mat[i, *])
  endfor
  return, out
end

;+
; Function:
;     spd_geopack_ta15_pt
;
; Purpose:
;     Expand a per-point (or per-row) quantity to [nc, nt]. A shared scalar is
;     returned as a scalar, which IDL broadcasts.
;
; Notes:
;     Per-point vectors are expanded with the outer product
;     v # replicate(1d0, nt) throughout this file: each element is v[i]*1,
;     exactly v[i], and it is several times faster than REBIN along the
;     second dimension.
;-

function spd_geopack_ta15_pt, v, nc, nt
  compile_opt idl2
  if n_elements(v) eq 1 then return, v[0]
  return, v # replicate(1d0, nt)
end

;+
; Function:
;     spd_geopack_ta15_tm
;
; Purpose:
;     Expand a per-term vector [nt] (shared by all points) to [nc, nt]. An
;     array that is already [nc, nt] (per-row parameters) is returned as is.
;-

function spd_geopack_ta15_tm, v, nc, nt
  compile_opt idl2
  if size(v, /n_dimensions) eq 2 then return, v
  return, rebin(reform(v, 1, nt), nc, nt, /sample)
end

;+
; Function:
;     spd_geopack_ta15_col
;
; Purpose:
;     Column J of a setup array: a scalar for one parameter row (vector
;     input), else the [m] column of an [m, J] array.
;-

function spd_geopack_ta15_col, a, j
  compile_opt idl2
  if size(a, /n_dimensions) le 1 then return, a[j]
  return, a[*, j]
end

;+
; Function:
;     spd_geopack_ta15_cols
;
; Purpose:
;     Columns J0:J1 of a setup array (vector for one row, else [m, n]).
;-

function spd_geopack_ta15_cols, a, j0, j1
  compile_opt idl2
  if size(a, /n_dimensions) le 1 then return, a[j0:j1]
  return, a[*, j0:j1]
end

;+
; Function:
;     spd_geopack_ta15_outer
;
; Purpose:
;     Per-row scalar times a per-term constant vector: V*C for one row,
;     else the [m, nt] array of V[i]*C[j] as the outer product V # C (each
;     element is one product, so the bits match the one-row form).
;-

function spd_geopack_ta15_outer, v, c
  compile_opt idl2
  if n_elements(v) eq 1 then return, v[0]*c
  return, v # double(c)
end

;+
; Function:
;     spd_geopack_ta15_sum
;
; Purpose:
;     Sum over terms of products D[k]*C[k] (TOTAL(D*C, /DOUBLE) of the
;     original vector code, which adds the terms in order starting from
;     zero). D is a K-vector or [1, K] array for one parameter row, else an
;     [m, K] array; the sum is then done term by term for all rows.
;-

function spd_geopack_ta15_sum, d, c
  compile_opt idl2
  if size(d, /n_dimensions) le 1 || (size(d, /dimensions))[0] eq 1 then $
    return, total(reform(d, n_elements(d))*c, /double)
  s = 0d0
  for k = 0L, n_elements(c)-1L do s = s + d[*, k]*c[k]
  return, s
end

;+
; Procedure:
;     spd_geopack_ta15_harm_group
;
; Purpose:
;     Sum the gradients of Cartesian harmonic shielding potentials for a
;     group of shielding expansions evaluated at the same points (the former
;     spd_geopack_ta15_harmonics, called once per expansion). Each potential
;     decays tailward as exp(x * kx), kx = sqrt(ky^2 + kz^2), and varies as
;     cos or sin in Y and Z.
;
;     The NS expansions of a group are concatenated, each padded with zero
;     terms (ky = kz = kx = w = 0) to NL terms. A padded term contributes a
;     zero (+0 or -0) after the expansion's own terms, so every sum equals
;     the original TOTAL over its own terms (only the sign of an exactly
;     zero sum could differ). Sums run over each expansion separately
;     (TOTAL over the first dimension of an [NL, NS] array is sequential).
;     The parity of one coordinate differs between expansions; both sin and
;     cos of that coordinate are computed and the right one is picked with
;     the precomputed index G.GATHER (G.ZGATHER: 1 for Z, 0 for Y).
;
; Inputs:
;     nc: Number of points (nc >= 2). x, y, z: [nc] positions.
;     g: Group structure from the setup: ky, kz, kx, w ([NL*NS] shared, or
;         [nc, NL*NS] per row), gather, zgather, nl, ns.
;     spd_geopack_ta15_harm_core takes ky, kz, kx, w already expanded to
;     [nc, NL*NS] (by spd_geopack_ta15_harm_group, or once per call by
;     spd_geopack_ta15_expand).
;
; Outputs:
;     hx, hy, hz: Field components of every expansion ([nc, NS]).
;-

pro spd_geopack_ta15_harm_core, nc, x, y, z, ky, kz, kx, w, gi, nl, ns, zgather, hx, hy, hz
  compile_opt idl2
  nt = nl*ns
  kyy = ky*(y # replicate(1d0, nt))
  kzz = kz*(z # replicate(1d0, nt))
  if zgather then begin
    ; Cosine in Y for all expansions; sine or cosine in Z.
    py = cos(kyy)
    dy = -ky*sin(kyy)
    sz = sin(kzz)
    cz = cos(kzz)
    pz = ([[sz], [cz]])[*, gi]
    dz = ([[kz*cz], [-kz*sz]])[*, gi]
  endif else begin
    ; Sine in Z for all expansions; cosine or sine in Y.
    sy = sin(kyy)
    cy = cos(kyy)
    py = ([[cy], [sy]])[*, gi]
    dy = ([[-ky*sy], [ky*cy]])[*, gi]
    pz = sin(kzz)
    dz = kz*cos(kzz)
  endelse
  amplitude = w * exp((x # replicate(1d0, nt))*kx)
  hx = total(reform(amplitude*kx*py*pz, nc, nl, ns), 2, /double)
  hy = total(reform(amplitude*dy*pz, nc, nl, ns), 2, /double)
  hz = total(reform(amplitude*py*dz, nc, nl, ns), 2, /double)
end

pro spd_geopack_ta15_harm_group, nc, x, y, z, g, hx, hy, hz
  compile_opt idl2
  nl = g.nl
  ns = g.ns
  nt = nl*ns
  spd_geopack_ta15_harm_core, nc, x, y, z, spd_geopack_ta15_tm(g.ky, nc, nt), $
    spd_geopack_ta15_tm(g.kz, nc, nt), spd_geopack_ta15_tm(g.kx, nc, nt), $
    spd_geopack_ta15_tm(g.w, nc, nt), g.gather, nl, ns, g.zgather, hx, hy, hz
end

;+
; Function:
;     spd_geopack_ta15_concat
;
; Purpose:
;     Concatenate the terms of several (up to six) shielding expansions
;     A0, A1, ..., padding each to NL terms with zeros (see
;     spd_geopack_ta15_harm_group). Each argument is a per-term vector
;     (shared) or an [m, nt] array (per row).
;
; Returns:
;     [NL*NS] vector for one row (m = 1), else [m, NL*NS].
;-

function spd_geopack_ta15_concat, nl, m, a0, a1, a2, a3, a4, a5
  compile_opt idl2
  ns = n_params() - 2
  if m eq 1 then begin
    out = dblarr(nl*ns)
    out[0] = a0
    out[nl] = a1
    if ns gt 2 then out[2*nl] = a2
    if ns gt 3 then out[3*nl] = a3
    if ns gt 4 then out[4*nl] = a4
    if ns gt 5 then out[5*nl] = a5
    return, out
  endif
  out = dblarr(m, nl*ns)
  for k = 0L, ns-1L do begin
    case k of
      0: v = a0
      1: v = a1
      2: v = a2
      3: v = a3
      4: v = a4
      5: v = a5
    endcase
    if size(v, /n_dimensions) eq 1 then v = spd_geopack_ta15_tm(v, m, n_elements(v))
    out[0, k*nl] = v
  endfor
  return, out
end

;+
; Procedure:
;     spd_geopack_ta15_loop
;
; Purpose:
;     Curl of the TA15 softened current-loop potential (the former
;     spd_geopack_ta15_loop_field) for one loop per point, as used by the
;     axisymmetric ring currents. Element-wise in all arguments.
;
; Inputs:
;     radius, thickness: loop radius and sheet half-width (scalars, or
;         arrays like x to evaluate several loops in one call).
;     slope: radial gradient of the half-width (0 for the ring currents).
;     x, y, z: [nc] positions (nc >= 2; spd_geopack_ta15_loop1 is the
;         one-point version).
;     pc: Polynomial coefficients from the table cache (see
;         spd_geopack_ta15_tables).
;-

pro spd_geopack_ta15_loop, radius, thickness, slope, x, y, z, pc, bx, by, bz
  compile_opt idl2
  rho = sqrt(x^2 + y^2)
  ; Match the small-radius extension used when fitting the amplitudes.
  r = rho > 1d-3
  q = (radius + r)^2 + z^2 + thickness^2
  p = 1d0 - 4d0*radius*r/q
  ; Inline Horner evaluation, identical to POLY(p, coefficients).
  a = pc.a
  b = pc.b
  poly_b = (((b[4]*p + b[3])*p + b[2])*p + b[1])*p + b[0]
  logp = alog(p)
  f = ((((a[4]*p + a[3])*p + a[2])*p + a[1])*p + a[0]) - logp*poly_b
  da = pc.da
  db = pc.db
  deriv = (((da[3]*p + da[2])*p + da[1])*p + da[0]) - poly_b/p - $
    logp*(((db[3]*p + db[2])*p + db[1])*p + db[0])
  ; With A_phi = f(p)/sqrt(q), B_rho = -dA_phi/dz and
  ; B_z = A_phi/r + dA_phi/dr. Include d(thickness)/dr for tail sheets.
  radial_scale = radius + r + thickness*slope
  dpr = (-4d0*radius/q) * (1d0 - 2d0*r*radial_scale/q)
  br = z * (f - 8d0*radius*r*deriv/q) / q^1.5d0
  bx = br * (x/r)
  by = br * (y/r)
  bz = (f/r + deriv*dpr - f*radial_scale/q) / sqrt(q)
  ; Points on the axis: the field of the loop on its axis.
  axis = where(rho le 1d-8, naxis)
  if naxis gt 0 then begin
    ra = (n_elements(radius) gt 1) ? radius[axis] : radius
    th = (n_elements(thickness) gt 1) ? thickness[axis] : thickness
    bx[axis] = 0d0 * ra
    by[axis] = bx[axis]
    bz[axis] = (!dpi/4d0) * ra / (ra^2 + z[axis]^2 + th^2)^1.5d0
  endif
end

;+
; Procedure:
;     spd_geopack_ta15_disk_thin
;
; Purpose:
;     Field of a thin disk current, used for the distant image currents of
;     the TA15 tail shielding (T89_2_DISK_THIN of TA_2015_B.f).
;     Element-wise in all arguments. XY2 is x^2+y^2, computed by the caller
;     (shared by the two images of a pair).
;-

pro spd_geopack_ta15_disk_thin, x, y, xy2, z, rmax, bx, by, bz
  compile_opt idl2
  radius = 1.41421356d0*rmax
  height = abs(z) + radius
  d = sqrt(xy2+height^2)
  weight = radius^2 / d^3
  parity = 1d0 - 2d0*(z lt 0d0)
  bx = -parity*weight*x
  by = -parity*weight*y
  bz = -weight*height
end

;+
; Procedure:
;     spd_geopack_ta15_tail
;
; Purpose:
;     Shielded TA15 tail current in the untilted frame, scaled by
;     (Pdyn/2)^pressure_power.
;
;     Unshielded part: 300 concentric current loops spaced by 0.5 RE with
;     power-law amplitudes and a variable sheet thickness (dmidn: half-
;     thickness at midnight; pw: power index of the current density radial
;     decrease; xc: shift along X; rn: inner edge radius). The loop radii,
;     amplitudes and their multiples 4*radius, -4*radius, 8*radius come
;     from the setup.
;
;     Shield: fitted Cartesian harmonics plus two pairs of distant thin-disk
;     images.
;
; Inputs:
;     s: Setup structure (spd_geopack_ta15_setup). nc: number of points
;     (nc >= 2; the one-point version is inlined in spd_geopack_ta15_eval1).
;     x, y, z: Untilted, pressure-scaled position (Earth radii).
;     tb: Table cache.
;     sx, sy, sz: Harmonic part of the shield at x, y, z (from the grouped
;         harmonics in spd_geopack_ta15_eval).
;     spd_geopack_ta15_tail_core takes the loop radii, their multiples and
;     amplitudes already expanded to [nc, 300] (by spd_geopack_ta15_tail,
;     or once per call by spd_geopack_ta15_expand).
;
; Outputs:
;     bx, by, bz: Field (nT).
;-

pro spd_geopack_ta15_tail, s, nc, x, y, z, tb, sx, sy, sz, bx, by, bz
  compile_opt idl2
  nt = 300L
  spd_geopack_ta15_tail_core, s, nc, x, y, z, tb, sx, sy, sz, $
    spd_geopack_ta15_tm(s.loop_radius, nc, nt), spd_geopack_ta15_tm(s.loop_4r, nc, nt), $
    spd_geopack_ta15_tm(s.loop_m4r, nc, nt), spd_geopack_ta15_tm(s.loop_8r, nc, nt), $
    spd_geopack_ta15_tm(s.loop_amp, nc, nt), bx, by, bz
end

pro spd_geopack_ta15_tail_core, s, nc, x, y, z, tb, sx, sy, sz, radius, four_r, minus4_r, eight_r, $
  amplitude, bx, by, bz
  compile_opt idl2
  pc = tb.loop_poly
  ; --- Unshielded tail current (sum over the 300 loops) ---
  dx = x - s.shift
  rho = sqrt(dx^2 + y^2)
  width = s.thickness + 3.5d0 * (rho+dx)*rho/(rho^2+25d0)
  slope = 175d0 * (rho+dx)/(rho^2+25d0)^2
  r = rho > 1d-3
  z2 = z^2
  th2 = width^2
  ; Radial components x/r and y/r do not depend on the loop.
  xr = dx/r
  yr = y/r
  nt = 300L
  zz = (z # replicate(1d0, nt))
  rr = (r # replicate(1d0, nt))
  z2 = (z2 # replicate(1d0, nt))
  th2 = (th2 # replicate(1d0, nt))
  ws = (width*slope) # replicate(1d0, nt)
  xr = (xr # replicate(1d0, nt))
  yr = (yr # replicate(1d0, nt))

  ; Loop field as in spd_geopack_ta15_loop, with the per-loop multiples
  ; of the radius taken from the setup (same bits as computing them here).
  ; rsum*rsum: same bits as rsum^2 (IDL squares by multiplication) and
  ; faster for arrays.
  rsum = radius + rr
  q = rsum*rsum + z2 + th2
  p = 1d0 - four_r*rr/q
  a = pc.a
  b = pc.b
  poly_b = (((b[4]*p + b[3])*p + b[2])*p + b[1])*p + b[0]
  logp = alog(p)
  f = ((((a[4]*p + a[3])*p + a[2])*p + a[1])*p + a[0]) - logp*poly_b
  da = pc.da
  db = pc.db
  deriv = (((da[3]*p + da[2])*p + da[1])*p + da[0]) - poly_b/p - $
    logp*(((db[3]*p + db[2])*p + db[1])*p + db[0])
  radial_scale = rsum + ws
  dpr = (minus4_r/q) * (1d0 - 2d0*rr*radial_scale/q)
  br = zz * (f - eight_r*rr*deriv/q) / q^1.5d0
  fx = br * xr
  fy = br * yr
  fz = (f/rr + deriv*dpr - f*radial_scale/q) / sqrt(q)
  ; Points on the axis of the loops: the field on the axis.
  axis = where(rho le 1d-8, naxis)
  if naxis gt 0 then begin
    ra = radius[axis, *]
    fx[axis, *] = 0d0 * ra
    fy[axis, *] = fx[axis, *]
    fz[axis, *] = (!dpi/4d0) * ra / (ra^2 + ((z[axis]^2) # replicate(1d0, 300L)) + $
      ((width[axis]^2) # replicate(1d0, 300L)))^1.5d0
  endif
  ux = total(amplitude*fx, 2, /double)
  uy = total(amplitude*fy, 2, /double)
  uz = total(amplitude*fz, 2, /double)

  ; --- Shielding field: harmonics (sx, sy, sz) plus two pairs of thin-disk images ---
  for i = 0L, 1L do begin
    distance = 50d0 + 20d0*i
    ddx = x - tb.tail_disk_x[i]
    xy2 = ddx^2+y^2
    spd_geopack_ta15_disk_thin, ddx, y, xy2, z-distance, s.tsh_rdisk, nx, ny, nz
    spd_geopack_ta15_disk_thin, ddx, y, xy2, z+distance, s.tsh_rdisk, qx, qy, qz
    amp = (i eq 0) ? s.tsh_amp0 : s.tsh_amp1
    sx = sx + amp*(nx+qx)
    sy = sy + amp*(ny+qy)
    sz = sz + amp*(nz+qz)
  endfor
  strength = s.tail_strength
  bx = (ux + sx)*strength
  by = (uy + sy)*strength
  bz = (uz + sz)*strength
end

;+
; Procedure:
;     spd_geopack_ta15_ring_map
;
; Purpose:
;     Geometry of the dayside compression of a TA15 ring current (first
;     half of the former spd_geopack_ta15_ring_deform): the point at which
;     the undeformed source is evaluated (sx, sy, sz) and the factors that
;     pull the source field back (spd_geopack_ta15_ring_pull). The polar
;     axis of this transformation is the Sun-Earth line. The geometry only
;     depends on the position and the ring shape/scale parameters, so the
;     three partial ring current modes share one map.
;-

pro spd_geopack_ta15_ring_map, eps, scale, x, y, z, nc, sx, sy, sz, g
  compile_opt idl2
  pos0 = scale * x
  pos1 = scale * y
  pos2 = scale * z
  cyl = sqrt(pos1^2 + pos2^2)
  r = sqrt(pos0^2 + cyl^2)
  theta = atan(cyl, pos0)
  st = sin(theta)
  ct = cos(theta)
  bend = 0.07d0 * r^eps
  t = theta - bend*st
  radial = 1d0 - 0.17d0 * sin(theta/2d0)^2
  dtt = 1d0 - bend*ct
  r_dtr = -eps * bend * st
  drt_over_r = -0.085d0*st
  sint = sin(t)
  cost = cos(t)
  ; Points near the X axis use the limiting values; give them a harmless
  ; denominator first so that no spurious floating-point error is raised.
  axis = where(~(cyl gt 1d-5), naxis)
  den = cyl
  sden = st
  if naxis gt 0 then begin
    den[axis] = 1d0
    sden[axis] = 1d0
  endif
  cp = pos1/den
  sp = pos2/den
  azimuth = sint/sden
  if naxis gt 0 then begin
    cp[axis] = 1d0
    sp[axis] = 0d0
    azimuth[axis] = dtt[axis]
  endif
  radius = radial*r
  sx = radius*cost
  sy = radius*sint*cp
  sz = radius*sint*sp
  ; Factors of the pull-back, as products in the original association.
  rdtt = radial*dtt
  g = {cp: cp, sp: sp, cost: cost, sint: sint, asint: abs(sint), st: st, ct: ct, $
    ar: azimuth*radial, ar2: azimuth*radial^2, rdtt: rdtt, drt: drt_over_r, $
    r_dtr: r_dtr, fp: radial*(rdtt - drt_over_r*r_dtr)}
end

;+
; Procedure:
;     spd_geopack_ta15_ring_pull
;
; Purpose:
;     Pull back an undeformed ring-current field (fx, fy, fz at the mapped
;     point) through the dayside compression described by G. The cofactor
;     of the position transformation preserves magnetic flux.
;-

pro spd_geopack_ta15_ring_pull, g, fx, fy, fz, bx, by, bz
  compile_opt idl2
  meridian = fy*g.cp + fz*g.sp
  fr = g.cost*fx + g.sint*meridian
  ft = g.cost*meridian - g.asint*fx
  fp = g.cp*fz - g.sp*fy
  ; In the orthogonal spherical basis the polar map contains a 2x2
  ; radial/polar block and one azimuthal scale; use its cofactors directly.
  br = g.ar*(g.rdtt*fr - g.drt*ft)
  bt = g.ar2*(ft - g.r_dtr*fr)
  bp = g.fp*fp
  meridian = g.st*br + g.ct*bt
  bx = g.ct*br - g.st*bt
  by = g.cp*meridian - g.sp*bp
  bz = g.sp*meridian + g.cp*bp
end

;+
; Procedure:
;     spd_geopack_ta15_axisymmetric
;
; Purpose:
;     Combine two softened loops for an axisymmetric TA15 ring current
;     (symmetric ring current SRC, or the axisymmetric part PRCS of the
;     partial ring current). Undeformed, untilted frame.
;
; Notes:
;     The first loop is deformed by the fitted cylindrical coordinate map.
;     Flux conservation gives the transformed field through its Jacobian.
;     FIT holds the 8 loop/map parameters, MODE0 and MODE1 the two columns
;     of the [7, 2] amplitudes MODES of the map harmonics. The three
;     products with MODES (map shift and its radial and vertical gradients)
;     are evaluated by two vector # matrix calls with the harmonic vectors
;     as columns (same kernel and bits as the original three vector # MODES
;     products, since the product is symmetric in its two vectors).
;-

pro spd_geopack_ta15_axisymmetric, fit, mode0, mode1, nc, x, y, z, pc, bx, by, bz
  compile_opt idl2
  rho = sqrt(x^2 + y^2) > 1d-9
  delta0 = (rho-fit[3]) / fit[2]
  delta1 = z / fit[2]
  phase0 = delta0 * fit[7]
  phase1 = delta1 * fit[7]
  envelope = exp(-(delta0^2 + delta1^2))
  s0 = sin(phase0)
  c0 = cos(phase0)
  c1 = cos(phase1)
  s1 = sin(phase1)
  s20 = sin(2d0*phase0)
  c20 = cos(2d0*phase0)
  c21 = cos(2d0*phase1)
  s21 = sin(2d0*phase1)
  ; Columns: map shift, its radial gradient, its vertical gradient.
  harmonics = dblarr(7, nc, 3)
  harmonics[0, *, 0] = 1d0
  harmonics[1, *, 0] = s0
  harmonics[2, *, 0] = c0
  harmonics[3, *, 0] = c1
  harmonics[4, *, 0] = s20
  harmonics[5, *, 0] = c20
  harmonics[6, *, 0] = c21
  harmonics[1, *, 1] = c0
  harmonics[2, *, 1] = -s0
  harmonics[4, *, 1] = 2d0*c20
  harmonics[5, *, 1] = -2d0*s20
  harmonics[3, *, 2] = -s1
  harmonics[6, *, 2] = -2d0*s21
  harmonics = reform(harmonics, 7, 3*nc, /overwrite)
  ; The caller's chunk size (256 points) keeps the 3*nc columns below the
  ; size at which IDL switches to a multithreaded kernel.
  m0 = mode0 # harmonics
  m1 = mode1 # harmonics
  adjustment0 = envelope * m0[0:nc-1]
  adjustment1 = envelope * m1[0:nc-1]
  gr0 = m0[nc:2*nc-1] & gr1 = m1[nc:2*nc-1]
  gz0 = m0[2*nc:3*nc-1] & gz1 = m1[2*nc:3*nc-1]
  scale0 = 1d0 + adjustment0
  scale1 = 1d0 + adjustment1
  ef = envelope*fit[7]
  jr0 = rho * (ef*gr0 - 2d0*delta0*adjustment0) / fit[2]
  jr1 = z * (ef*gr1 - 2d0*delta0*adjustment1) / fit[2]
  jz0 = rho * (ef*gz0 - 2d0*delta1*adjustment0) / fit[2]
  jz1 = z * (ef*gz1 - 2d0*delta1*adjustment1) / fit[2]
  jr0 += scale0
  jz1 += scale1

  spd_geopack_ta15_loop, fit[3], fit[4], 0d0, scale0*x, scale0*y, scale1*z, pc, ux, uy, uz
  ux *= 34d0
  uy *= 34d0
  uz *= 34d0
  spd_geopack_ta15_loop, fit[5], fit[6], 0d0, x, y, z, pc, sx, sy, sz
  sx *= 34d0
  sy *= 34d0
  sz *= 34d0
  br = (x*ux + y*uy)/rho
  radial_field = scale0*(jz1*br - jz0*uz)
  wx = radial_field*x/rho
  wy = radial_field*y/rho
  wz = scale0*(jr0*uz - jr1*br)
  bx = fit[0]*wx + fit[1]*sx
  by = fit[0]*wy + fit[1]*sy
  bz = fit[0]*wz + fit[1]*sz
end

;+
; Procedure:
;     spd_geopack_ta15_quad_mode
;
; Purpose:
;     Meridional profile of one TA15 partial ring current mode and its
;     directional derivative (Tsyganenko and Andreeva, 2015, equations 14-15).
;     The radial and polar profiles use separate sets of 56 fitted parameters
;     (A). Written out term by term (three peak centers, six terms) so that it
;     works element-wise for any number of points; every expression keeps
;     the association of the original vector code.
;
; Inputs:
;     a: 56 fitted parameters (a[47:49] premultiplied by a[35]).
;     r, s, c: radius, sin and cos of the colatitude (scalars or [nc]).
;     s2, alpha: s^2 > 1d-10 and the clipped s2/r (computed by the caller).
;     polar: 1 for the polar profile (derivative along theta), 0 for the
;         radial one (derivative along r).
;-

pro spd_geopack_ta15_quad_mode, a, r, s, c, s2, alpha, polar, value, derivative
  compile_opt idl2
  width_var = a[19]*(r/10d0)^a[20]
  width = a[18]+width_var
  width2 = width^2
  plus0 = sqrt((alpha+a[44])^2 + width2)
  plus1 = sqrt((alpha+a[45])^2 + width2)
  plus2 = sqrt((alpha+a[46])^2 + width2)
  minus0 = sqrt((alpha-a[44])^2 + width2)
  minus1 = sqrt((alpha-a[45])^2 + width2)
  minus2 = sqrt((alpha-a[46])^2 + width2)
  sum0 = plus0+minus0
  sum1 = plus1+minus1
  sum2 = plus2+minus2
  peak0 = 2d0/sum0
  peak1 = 2d0/sum1
  peak2 = 2d0/sum2
  alpha37 = alpha^a[37]
  t0 = 1d0
  t1 = peak0^a[47]
  t2 = peak1^a[36]*alpha37
  t3 = peak0^a[48]
  t4 = peak0^a[49]
  t5 = peak2^a[35]*(1d0-alpha)^a[37]

  ; numer = [1, lat] # amp, lat = s2^(2*a[33:34]), amp = reform(a[0:17],3,6):
  ; a three-term vector # matrix product, which IDL sums sequentially.
  pw0 = 2d0*a[33]
  pw1 = 2d0*a[34]
  lat0 = s2^pw0
  lat1 = s2^pw1
  n0 = (a[0] + lat0*a[1]) + lat1*a[2]
  n1 = (a[3] + lat0*a[4]) + lat1*a[5]
  n2 = (a[6] + lat0*a[7]) + lat1*a[8]
  n3 = (a[9] + lat0*a[10]) + lat1*a[11]
  n4 = (a[12] + lat0*a[13]) + lat1*a[14]
  n5 = (a[15] + lat0*a[16]) + lat1*a[17]
  ; Denominators 1 + (r/r_k)^p_k + ((r/z_k)^2 c^2)^q_k.
  c2 = c^2
  rf0 = (r/a[21])^a[22]
  rf1 = (r/a[23])^a[24]
  rf2 = (r/a[25])^a[26]
  rf3 = (r/a[27])^a[28]
  rf4 = (r/a[29])^a[30]
  rf5 = (r/a[31])^a[32]
  zs0 = (r/a[38])^2
  zs1 = (r/a[39])^2
  zs2 = (r/a[40])^2
  zs3 = (r/a[41])^2
  zs4 = (r/a[42])^2
  zs5 = (r/a[43])^2
  zb0 = zs0*c2
  zb1 = zs1*c2
  zb2 = zs2*c2
  zb3 = zs3*c2
  zb4 = zs4*c2
  zb5 = zs5*c2
  v0 = zb0^a[50]
  v1 = zb1^a[51]
  v2 = zb2^a[52]
  v3 = zb3^a[53]
  v4 = zb4^a[54]
  v5 = zb5^a[55]
  d0 = 1d0 + rf0 + v0
  d1 = 1d0 + rf1 + v1
  d2 = 1d0 + rf2 + v2
  d3 = 1d0 + rf3 + v3
  d4 = 1d0 + rf4 + v4
  d5 = 1d0 + rf5 + v5
  w0 = t0/d0
  w1 = t1/d1
  w2 = t2/d2
  w3 = t3/d3
  w4 = t4/d4
  w5 = t5/d5
  value = 0d0 + n0*w0 + n1*w1 + n2*w2 + n3*w3 + n4*w4 + n5*w5

  ; Differentiate the six terms as products. The divergence condition
  ; requires d(beta_r)/dr for one fit and d(b_theta)/dtheta for the other.
  if polar then begin
    sc2 = 2d0*s*c
    da = sc2/r
    dw = 0d0
    dlat0 = sc2*pw0*s2^(pw0-1d0)
    dlat1 = sc2*pw1*s2^(pw1-1d0)
    dn0 = (0d0*a[0] + dlat0*a[1]) + dlat1*a[2]
    dn1 = (0d0*a[3] + dlat0*a[4]) + dlat1*a[5]
    dn2 = (0d0*a[6] + dlat0*a[7]) + dlat1*a[8]
    dn3 = (0d0*a[9] + dlat0*a[10]) + dlat1*a[11]
    dn4 = (0d0*a[12] + dlat0*a[13]) + dlat1*a[14]
    dn5 = (0d0*a[15] + dlat0*a[16]) + dlat1*a[17]
    msc = -2d0*s*c
    dd0 = msc*zs0*a[50]*zb0^(a[50]-1d0)
    dd1 = msc*zs1*a[51]*zb1^(a[51]-1d0)
    dd2 = msc*zs2*a[52]*zb2^(a[52]-1d0)
    dd3 = msc*zs3*a[53]*zb3^(a[53]-1d0)
    dd4 = msc*zs4*a[54]*zb4^(a[54]-1d0)
    dd5 = msc*zs5*a[55]*zb5^(a[55]-1d0)
  endif else begin
    da = -alpha/r
    dw = a[20]*width_var/r
    dn0 = 0d0 & dn1 = 0d0 & dn2 = 0d0 & dn3 = 0d0 & dn4 = 0d0 & dn5 = 0d0
    dd0 = (a[22]*rf0 + 2d0*a[50]*v0)/r
    dd1 = (a[24]*rf1 + 2d0*a[51]*v1)/r
    dd2 = (a[26]*rf2 + 2d0*a[52]*v2)/r
    dd3 = (a[28]*rf3 + 2d0*a[53]*v3)/r
    dd4 = (a[30]*rf4 + 2d0*a[54]*v4)/r
    dd5 = (a[32]*rf5 + 2d0*a[55]*v5)/r
  endelse
  wdw = width*dw
  dlog0 = -(((alpha+a[44])*da+wdw)/plus0 + ((alpha-a[44])*da+wdw)/minus0)/sum0
  dlog1 = -(((alpha+a[45])*da+wdw)/plus1 + ((alpha-a[45])*da+wdw)/minus1)/sum1
  dlog2 = -(((alpha+a[46])*da+wdw)/plus2 + ((alpha-a[46])*da+wdw)/minus2)/sum2
  a37da = a[37]*da
  sl0 = 0d0
  sl1 = a[47]*dlog0
  sl2 = a[36]*dlog1+a37da/alpha
  sl3 = a[48]*dlog0
  sl4 = a[49]*dlog0
  sl5 = a[35]*dlog2-a37da/(1d0-alpha)
  derivative = 0d0 + w0*(dn0 + n0*(sl0 - dd0/d0)) + w1*(dn1 + n1*(sl1 - dd1/d1)) + $
    w2*(dn2 + n2*(sl2 - dd2/d2)) + w3*(dn3 + n3*(sl3 - dd3/d3)) + $
    w4*(dn4 + n4*(sl4 - dd4/d4)) + w5*(dn5 + n5*(sl5 - dd5/d5))
end

;+
; Procedure:
;     spd_geopack_ta15_prc_modes
;
; Purpose:
;     Undeformed noon-midnight (NM) and dawn-dusk (DD) partial ring current
;     fields in GSM components at the same point (the former
;     spd_geopack_ta15_prc_nm and spd_geopack_ta15_prc_dd). Spherical
;     components follow Tsyganenko and Andreeva (2015), section 4.2.1; the
;     azimuthal component follows from div(B) = 0 (equation 13). The DD
;     field is the NM field rotated by 90 degrees about Z, i.e. the NM field
;     evaluated at (-y, x, z) and rotated back. Both evaluations share the
;     radius and colatitude (x^2+y^2 is symmetric), hence the meridional
;     profiles; only the longitude differs. The spherical conversions are
;     those of spd_geopack_sphcar and spd_geopack_bspcar, inlined.
;-

pro spd_geopack_ta15_prc_modes, nc, x, y, z, tb, nx, ny, nz, dx, dy, dz
  compile_opt idl2
  ; spd_geopack_sphcar, /to_sphere (shared radius and colatitude).
  equatorial = sqrt((x*x) + (y*y))
  r = sqrt((equatorial*equatorial) + (z*z))
  theta = atan(equatorial, z)
  lon_nm = atan(y, x)
  lon_dd = atan(x, -y)
  ; GEOPACK uses the zero meridian on the polar axis.
  axis = where(equatorial eq 0d0, naxis)
  if naxis gt 0 then begin
    lon_nm[axis] = 0d0
    lon_dd[axis] = 0d0
  endif
  phi_nm = (lon_nm + (lon_nm lt 0d0)*(2d0*!dpi))
  phi_dd = (lon_dd + (lon_dd lt 0d0)*(2d0*!dpi))
  ; A tiny negative longitude rounds to exactly 2 pi when shifted; that
  ; direction is longitude 0.
  full = where(phi_nm ge 2d0*!dpi, nfull)
  if nfull gt 0 then phi_nm[full] = 0d0
  full = where(phi_dd ge 2d0*!dpi, nfull)
  if nfull gt 0 then phi_dd[full] = 0d0

  ; Meridional profiles (spd_geopack_ta15_prc_spherical).
  s = sin(theta)
  c = cos(theta)
  s2 = s^2 > 1d-10
  alpha = s2/r
  clip = where(alpha ge 1d0, nclip)
  if nclip gt 0 then alpha[clip] = 0.9999d0
  spd_geopack_ta15_quad_mode, tb.prc_abr, r, s, c, s2, alpha, 0b, radial, dr
  spd_geopack_ta15_quad_mode, tb.prc_abt, r, s, c, s2, alpha, 1b, polar, dt
  bp_factor = s^2*c*(2d0*radial+r*dr) + s*dt + c*polar

  ; Noon-midnight mode, then spd_geopack_bspcar.
  cp = cos(phi_nm)
  sp = sin(phi_nm)
  br = cp*s*c*radial
  bt = cp*polar
  bp = -sp * bp_factor
  horizontal = br*s + bt*c
  nx = horizontal*cp - bp*sp
  ny = horizontal*sp + bp*cp
  nz = br*c - bt*s
  ; Dawn-dusk mode: same profiles at longitude phi_dd, rotated back.
  cp = cos(phi_dd)
  sp = sin(phi_dd)
  br = cp*s*c*radial
  bt = cp*polar
  bp = -sp * bp_factor
  horizontal = br*s + bt*c
  fx = horizontal*cp - bp*sp
  fy = horizontal*sp + bp*cp
  dz = br*c - bt*s
  dx = fy
  dy = -fx
end

;+
; Procedure:
;     spd_geopack_ta15_src
;
; Purpose:
;     Shielded TA15 symmetric ring current (SRC) in the untilted frame:
;     the compressed axisymmetric field plus its fitted shielding field.
;
; Inputs:
;     s: Setup structure. nc: number of points. x, y, z: Untilted,
;     pressure-scaled position (Earth radii). tb: Table cache.
;     hx, hy, hz: Harmonic shielding field at x, y, z (grouped harmonics).
;
; Outputs:
;     bx, by, bz: Field (nT).
;-

pro spd_geopack_ta15_src, s, nc, x, y, z, tb, hx, hy, hz, bx, by, bz
  compile_opt idl2
  spd_geopack_ta15_ring_map, s.src_shape, s.src_scale, x, y, z, nc, mx, my, mz, g
  spd_geopack_ta15_axisymmetric, tb.src_fit, tb.src_mode0, tb.src_mode1, nc, mx, my, mz, tb.loop_poly, fx, fy, fz
  spd_geopack_ta15_ring_pull, g, fx, fy, fz, ux, uy, uz
  bx = hx + ux
  by = hy + uy
  bz = hz + uz
end

;+
; Procedure:
;     spd_geopack_ta15_prc
;
; Purpose:
;     Shielded TA15 partial ring current (PRC) in the untilted frame: the
;     noon-midnight, dawn-dusk and axisymmetric modes, each compressed on the
;     dayside and combined with its fitted shielding field. The mode weights
;     depend on the fitted phase. All three modes share one compression map.
;
; Inputs:
;     s: Setup structure. nc: number of points. x, y, z: Untilted,
;     pressure-scaled position (Earth radii). tb: Table cache.
;     hx, hy, hz: Harmonic shielding fields at x, y, z of the three modes
;     (noon-midnight, dawn-dusk, axisymmetric): 3-vectors for nc = 1, else
;     [nc, 3].
;
; Outputs:
;     bx, by, bz: Field (nT).
;-

pro spd_geopack_ta15_prc, s, nc, x, y, z, tb, hx, hy, hz, bx, by, bz
  compile_opt idl2
  spd_geopack_ta15_ring_map, s.prc_shape, s.prc_scale, x, y, z, nc, mx, my, mz, g
  spd_geopack_ta15_prc_modes, nc, mx, my, mz, tb, nmx, nmy, nmz, ddx, ddy, ddz
  spd_geopack_ta15_axisymmetric, tb.prcs_fit, tb.prcs_mode0, tb.prcs_mode1, nc, mx, my, mz, tb.loop_poly, fx, fy, fz
  w0 = s.prc_w0
  w1 = s.prc_w1
  spd_geopack_ta15_ring_pull, g, nmx, nmy, nmz, ux, uy, uz
  bx = 0d0 + w0*(ux+hx[*, 0])
  by = 0d0 + w0*(uy+hy[*, 0])
  bz = 0d0 + w0*(uz+hz[*, 0])
  spd_geopack_ta15_ring_pull, g, ddx, ddy, ddz, ux, uy, uz
  bx = bx + w1*(ux+hx[*, 1])
  by = by + w1*(uy+hy[*, 1])
  bz = bz + w1*(uz+hz[*, 1])
  spd_geopack_ta15_ring_pull, g, fx, fy, fz, ux, uy, uz
  bx = bx + 1d0*(ux+hx[*, 2])
  by = by + 1d0*(uy+hy[*, 2])
  bz = bz + 1d0*(uz+hz[*, 2])
end

;+
; Function:
;     spd_geopack_ta15_wires
;
; Purpose:
;     Geometry of the Region 1 field-aligned current filaments. The TA15
;     filament prescription (Tsyganenko and Andreeva, 2015, section 4.4)
;     sets the footpoint positions and wire widths. Northern and southern
;     wires are flattened into one array (radius varying fastest); the 700
;     straight segments (14 per filament, 50 filaments) are returned with
;     their start points, directions, end widths and current weights.
;
; Inputs:
;     wc: Constant part of the geometry (shell radii, longitudes, segment
;         indices, widths, weights; spd_geopack_ta15_tables).
;     colat, spread, tilt: scalars (one parameter row) or [m] vectors.
;
; Returns:
;     Structure of [700] vectors (one row) or [m, 700] arrays.
;-

function spd_geopack_ta15_wires, wc, colat, spread, tilt
  compile_opt idl2
  m = n_elements(colat)
  nw = wc.nw
  outer = wc.outer
  south = wc.south
  start = wc.start
  finish = wc.finish
  if m eq 1 then begin
    foot = colat + spread * wc.sin_half2
    foot = foot + south * (!dpi - 2d0 * foot) - 0.07d0 * tilt * wc.cos_lon
    ; All filaments begin at the origin. On the outer shells, rescale the
    ; denominator by sin(foot)^6 to evaluate polar footpoints without division.
    r = wc.r_outer
    sf = abs(sin(foot[outer]))
    sf2 = sf*sf
    denominator = 1d0 + wc.r3m1*sf2*sf2*sf2
    sine = dblarr(nw)
    sine[outer] = (sf*sqrt(r / denominator^(1d0/3d0))) < 1d0
    angle = asin(sine)
    rho = r*sine[outer]/8d0
    rho2 = rho*rho
    warp = 8d0 * tan(tilt) * (sqrt(sqrt(1d0 + rho2*rho2)) - 1d0)
    angle = angle + south * (!dpi - 2d0*angle)
    angle[outer] += warp * sine[outer] / r
    rsin = wc.radius * sin(angle)
    wx = rsin * wc.cos_lon
    wy = rsin * wc.sin_lon
    wz = wc.radius * cos(angle)
    return, {x: wx[start], y: wy[start], z: wz[start], $
      dx: wx[finish]-wx[start], dy: wy[finish]-wy[start], dz: wz[finish]-wz[start], $
      w0: wc.w0, weight: wc.weight, w00: wc.w00, w11: wc.w11, w01: wc.w01}
  endif
  ; Several parameter rows: the same expressions on [m, 750] arrays.
  no = n_elements(outer)
  southg = spd_geopack_ta15_tm(south, m, nw)
  foot = (colat # replicate(1d0, nw)) + (spread # replicate(1d0, nw)) * spd_geopack_ta15_tm(wc.sin_half2, m, nw)
  foot = foot + southg * (!dpi - 2d0 * foot) - ((0.07d0 * tilt) # replicate(1d0, nw)) * $
    spd_geopack_ta15_tm(wc.cos_lon, m, nw)
  r = spd_geopack_ta15_tm(wc.r_outer, m, no)
  sf = abs(sin(foot[*, outer]))
  sf2 = sf*sf
  denominator = 1d0 + spd_geopack_ta15_tm(wc.r3m1, m, no)*sf2*sf2*sf2
  sine = dblarr(m, nw)
  souter = (sf*sqrt(r / denominator^(1d0/3d0))) < 1d0
  sine[*, outer] = souter
  angle = asin(sine)
  rho = r*souter/8d0
  rho2 = rho*rho
  warp = ((8d0 * tan(tilt)) # replicate(1d0, no)) * (sqrt(sqrt(1d0 + rho2*rho2)) - 1d0)
  angle = angle + southg * (!dpi - 2d0*angle)
  angle[*, outer] += warp * souter / r
  rg = spd_geopack_ta15_tm(wc.radius, m, nw)
  rsin = rg * sin(angle)
  wx = rsin * spd_geopack_ta15_tm(wc.cos_lon, m, nw)
  wy = rsin * spd_geopack_ta15_tm(wc.sin_lon, m, nw)
  wz = rg * cos(angle)
  sx = wx[*, start]
  sy = wy[*, start]
  sz = wz[*, start]
  return, {x: sx, y: sy, z: sz, $
    dx: wx[*, finish]-sx, dy: wy[*, finish]-sy, dz: wz[*, finish]-sz, $
    w0: wc.w0, weight: wc.weight, w00: wc.w00, w11: wc.w11, w01: wc.w01}
end

;+
; Procedure:
;     spd_geopack_ta15_fac
;
; Purpose:
;     Evaluate the regular and antisymmetric Region 1 current fields:
;     integrate Biot-Savart along the 14 straight segments of every
;     filament (wire geometry from the setup). The products of the end
;     widths (w0*w0, w1*w1, w0*w1) are constants of the geometry and come
;     precomputed with it. NC >= 2 points (the one-point version is inlined
;     in spd_geopack_ta15_eval1). spd_geopack_ta15_fac_core takes the wire
;     arrays already expanded to [nc, 700] (by spd_geopack_ta15_fac, or once
;     per call by spd_geopack_ta15_expand); W0 is the unexpanded vector of
;     segment start widths.
;
; Outputs:
;     rx, ry, rz: regular mode. ax, ay, az: antisymmetric mode.
;-

pro spd_geopack_ta15_fac, s, nc, x, y, z, rx, ry, rz, ax, ay, az
  compile_opt idl2
  wires = s.wires
  nt = 700L
  spd_geopack_ta15_fac_core, s, nc, x, y, z, spd_geopack_ta15_tm(wires.x, nc, nt), $
    spd_geopack_ta15_tm(wires.y, nc, nt), spd_geopack_ta15_tm(wires.z, nc, nt), $
    spd_geopack_ta15_tm(wires.dx, nc, nt), spd_geopack_ta15_tm(wires.dy, nc, nt), $
    spd_geopack_ta15_tm(wires.dz, nc, nt), spd_geopack_ta15_tm(wires.w00, nc, nt), $
    spd_geopack_ta15_tm(wires.w11, nc, nt), spd_geopack_ta15_tm(wires.w01, nc, nt), $
    spd_geopack_ta15_tm(wires.weight, nc, nt), wires.w0, rx, ry, rz, ax, ay, az
end

pro spd_geopack_ta15_fac_core, s, nc, x, y, z, wxs, wys, wzs, wdx, wdy, wdz, w00, w11, w01, $
  weight, w0, rx, ry, rz, ax, ay, az
  compile_opt idl2
  cs = s.tilt_cos
  sn = s.tilt_sin
  nt = 700L
  px = (x*cs - z*sn) # replicate(1d0, nt)
  py = (y # replicate(1d0, nt))
  pz = (x*sn + z*cs) # replicate(1d0, nt)
  qx = px - wxs
  qy = py - wys
  qz = pz - wzs
  ex = qx - wdx
  ey = qy - wdy
  ez = qz - wdz
  ; For linearly varying width, integrate 1/|q|^3 in four dimensions,
  ; q = [r - r_wire, width]. The two endpoint norms give the exact integral.
  n0 = sqrt(qx*qx + qy*qy + qz*qz + w00)
  n1 = sqrt(ex*ex + ey*ey + ez*ez + w11)
  dot = qx*ex + qy*ey + qz*ez + w01
  product = n0*n1
  numerator = weight * (n0+n1)
  denominator = product*(product+dot)
  ; At the common origin each first segment is radial, so its Biot-Savart
  ; cross product vanishes everywhere along the segment.
  origin = where(x eq 0d0 and y eq 0d0 and z eq 0d0, norigin)
  if norigin gt 0 then begin
    first = where(w0 eq 0d0, nfirst)
    if nfirst gt 0 then begin
      numerator[origin # replicate(1L, nfirst) + nc * (replicate(1L, norigin) # first)] = 0d0
      denominator[origin # replicate(1L, nfirst) + nc * (replicate(1L, norigin) # first)] = 1d0
    endif
  endif
  factor = numerator / denominator
  cx = factor*(wdy*qz - wdz*qy)
  cy = factor*(wdz*qx - wdx*qz)
  cz = factor*(wdx*qy - wdy*qx)
  ; Northern wires are segments 0-349, southern ones 350-699.
  hx = total(reform(cx, nc, 350, 2, /overwrite), 2, /double)
  hy = total(reform(cy, nc, 350, 2, /overwrite), 2, /double)
  hz = total(reform(cz, nc, 350, 2, /overwrite), 2, /double)
  nx = hx[*, 0] & sx = hx[*, 1]
  ny = hy[*, 0] & sy = hy[*, 1]
  nz = hz[*, 0] & sz = hz[*, 1]
  northx = nx*cs + nz*sn
  northz = nz*cs - nx*sn
  southx = sx*cs + sz*sn
  southz = sz*cs - sx*sn
  rx = northx + southx
  ry = ny + sy
  rz = northz + southz
  ; The released fits use a rounded current normalization for the odd mode.
  k = 15.69563d0 * 63.712d0/1000d0
  ax = (northx - southx) * k
  ay = (ny - sy) * k
  az = (northz - southz) * k
end

;+
; Procedure:
;     spd_geopack_ta15_dipole
;
; Purpose:
;     Field of a point dipole with moment 30574 nT RE^3 tilted from the Z
;     axis toward +X, axis = [sin(tilt), 0, cos(tilt)] (AX, AZ). Used for the
;     image dipoles of the TA15 dipole shielding field. Element-wise in x,
;     y, z; the sums keep the order of TOTAL over the three components.
;-

pro spd_geopack_ta15_dipole, ax, az, x, y, z, bx, by, bz
  compile_opt idl2
  r2 = 0d0 + x^2 + y^2 + z^2
  t3 = 3d0 * (0d0 + ax*x + 0d0*y + az*z)
  f = 30574d0 / r2^1.5d0
  bx = f * (ax - t3*x/r2)
  by = f * (0d0 - t3*y/r2)
  bz = f * (az - t3*z/r2)
end

;+
; Procedure:
;     spd_geopack_ta15_dipole_shield
;
; Purpose:
;     TA15 magnetopause shielding field of the Earth's dipole: Cartesian
;     harmonic expansions for the perpendicular and parallel dipole
;     components plus two image dipoles, scaled with solar wind pressure and
;     depending on IMF Bz. The amplitudes come from the setup.
;
; Inputs:
;     s: Setup structure. nc: number of points. rx, ry, rz: GSM position
;     (Earth radii) times the pressure compression (Pdyn/2.01)^0.194.
;     tb: Table cache. px, py, pz and qx, qy, qz: perpendicular and
;     parallel harmonic expansions at rx, ry, rz (grouped harmonics).
;
; Outputs:
;     bx, by, bz: Shielding field (nT).
;-

pro spd_geopack_ta15_dipole_shield, s, nc, rx, ry, rz, tb, px, py, pz, qx, qy, qz, bx, by, bz
  compile_opt idl2
  ; Perpendicular expansion (px, py, pz) and the first image dipole.
  spd_geopack_ta15_dipole, tb.dip_axis0[0], tb.dip_axis0[1], rx-tb.dip_shift[0], ry, rz, dx, dy, dz
  amp = s.dip_amp16
  fx = px + amp*dx
  fy = py + amp*dy
  fz = pz + amp*dz
  ; Parallel expansion (qx, qy, qz) and the second image dipole.
  fx = fx + qx
  fy = fy + qy
  fz = fz + qz
  spd_geopack_ta15_dipole, tb.dip_axis1[0], tb.dip_axis1[1], rx-tb.dip_shift[1], ry, rz, dx, dy, dz
  image = s.dip_image
  c3 = s.scale^3
  bx = c3 * (fx + image*dx)
  by = c3 * (fy + image*dy)
  bz = c3 * (fz + image*dz)
end

;+
; Procedure:
;     spd_geopack_ta15_deform_map
;
; Purpose:
;     Map that transforms the untilted TA15 sources into the tilted GSM
;     geometry: the mapped point (mx, my, mz) and the 3x3 cofactor matrix
;     of its Jacobian (AREA: a structure of nine [nc] entries a<row><col>).
;     NC >= 2 points (the one-point version is inlined in
;     spd_geopack_ta15_eval1).
;
; References:
;     Tsyganenko (2014), section 3.2, doi:10.1002/2013JA019346.
;     TA15 uses the fitted meridional stretch and omits IMF twisting in the second rotation.
;
; Notes:
;     The map is sampled with a fourth-order centered stencil (13 points per
;     position, stored as [nc, 13] arrays). It is the same for the tail, SRC
;     and PRC, so it is computed once per call (the original code cached it
;     between the three calls).
;-

pro spd_geopack_ta15_deform_map, s, tb, nc, ps, x, y, z, mx, my, mz, area
  compile_opt idl2
  h = s.hinge
  b = s.warp
  ; Sample the coordinate map with a fourth-order centered stencil. Only
  ; the smooth geometry is differenced; the source field is evaluated once.
  ; Near the Y axis the X-Z stretch changes quickly with azimuth.
  ; Keep the transverse stencil local without shrinking the Y stencil.
  transverse = sqrt(x^2 + z^2)
  step_xz = 1d-4 * (transverse > 0.01d0)
  step_y = 1d-4 * (abs(y) > 1d0)
  delta = [-2d0,-1d0,1d0,2d0]
  px = (x # replicate(1d0, 13))
  py = (y # replicate(1d0, 13))
  pz = (z # replicate(1d0, 13))
  dg = spd_geopack_ta15_tm(delta, nc, 4)
  px[*, 1:4] += (step_xz # replicate(1d0, 4))*dg
  py[*, 5:8] += (step_y # replicate(1d0, 4))*dg
  pz[*, 9:12] += (step_xz # replicate(1d0, 4))*dg
  hh = spd_geopack_ta15_pt(h, nc, 13)
  pps = spd_geopack_ta15_pt(ps, nc, 13)
  sps = spd_geopack_ta15_pt(sin(ps), nc, 13)
  cps = spd_geopack_ta15_pt(cos(ps), nc, 13)
  ; Warping coefficients: scalars for a shared row, else [nc, 13].
  if size(b, /n_dimensions) eq 2 then begin
    b0 = (b[*, 0] # replicate(1d0, 13)) & b1 = (b[*, 1] # replicate(1d0, 13))
    b2 = (b[*, 2] # replicate(1d0, 13)) & b3 = (b[*, 3] # replicate(1d0, 13))
    b4 = (b[*, 4] # replicate(1d0, 13)) & b5 = (b[*, 5] # replicate(1d0, 13))
    b6 = (b[*, 6] # replicate(1d0, 13)) & b7 = (b[*, 7] # replicate(1d0, 13))
    b8 = (b[*, 8] # replicate(1d0, 13))
  endif else begin
    b0 = b[0] & b1 = b[1] & b2 = b[2] & b3 = b[3] & b4 = b[4]
    b5 = b[5] & b6 = b[6] & b7 = b[7] & b8 = b[8]
  endelse
  h2 = hh^2
  h4 = hh^4
  rho2 = px^2 + pz^2
  rho = sqrt(rho2)
  safe = rho + (rho eq 0d0)
  c = px/safe
  s_ = pz/safe
  root = sqrt(sqrt(rho2^2+h4))
  divisor = (root+hh)*(root^2+h2)
  height = pps*rho2^2/divisor + sps*px + cps*pz
  envelope = height^2/(h2+height^2)
  angular = 1d0 - envelope*(b0+c*b1+(2d0*c^2-1d0)*b2)
  angle = pps * angular * (1d0 + px*rho2/divisor)
  st = pps*s_
  s_2 = s_^2
  stretch = 1d0 + (rho/h2)*st*(b3+b4*s_2+b5*st) + $
    (rho2/hh^3)*st*(b6+b7*s_2+b8*st)
  ca = cos(angle)
  sa = sin(angle)
  u = stretch*(ca*px - sa*pz)
  v = stretch*(sa*px + ca*pz)

  ; The second deformation rotates about X, retaining the radius in Y-Z.
  rho2 = py^2 + v^2
  root = sqrt(sqrt(rho2^2+h4))
  twist = pps*exp(u/(2d0*hh))*py*rho2/((root+hh)*(root^2+h2))
  ct = cos(twist)
  stw = sin(twist)
  cy = ct*py - stw*v
  cz = stw*py + ct*v
  mx = u[*, 0]
  my = cy[*, 0]
  mz = cz[*, 0]
  ; Fourth-order centered differences along X (columns 1-4), Y (5-8) and
  ; Z (9-12).
  jxx = (8d0*(u[*, 3]-u[*, 2]) - (u[*, 4]-u[*, 1]))/12d0/step_xz
  jxy = (8d0*(cy[*, 3]-cy[*, 2]) - (cy[*, 4]-cy[*, 1]))/12d0/step_xz
  jxz = (8d0*(cz[*, 3]-cz[*, 2]) - (cz[*, 4]-cz[*, 1]))/12d0/step_xz
  jyx = (8d0*(u[*, 7]-u[*, 6]) - (u[*, 8]-u[*, 5]))/12d0/step_y
  jyy = (8d0*(cy[*, 7]-cy[*, 6]) - (cy[*, 8]-cy[*, 5]))/12d0/step_y
  jyz = (8d0*(cz[*, 7]-cz[*, 6]) - (cz[*, 8]-cz[*, 5]))/12d0/step_y
  jzx = (8d0*(u[*, 11]-u[*, 10]) - (u[*, 12]-u[*, 9]))/12d0/step_xz
  jzy = (8d0*(cy[*, 11]-cy[*, 10]) - (cy[*, 12]-cy[*, 9]))/12d0/step_xz
  jzz = (8d0*(cz[*, 11]-cz[*, 10]) - (cz[*, 12]-cz[*, 9]))/12d0/step_xz
  ; For a flux-preserving map, each B component is the flux through a
  ; mapped unit area. Cross the corresponding columns of the Jacobian
  ; (CROSSP(a, b) = [a1 b2 - a2 b1, a2 b0 - a0 b2, a0 b1 - a1 b0]).
  ; Column 0 = jy x jz, column 1 = jz x jx, column 2 = jx x jy.
  area = {a00: jyy*jzz-jyz*jzy, a10: jyz*jzx-jyx*jzz, a20: jyx*jzy-jyy*jzx, $
    a01: jzy*jxz-jzz*jxy, a11: jzz*jxx-jzx*jxz, a21: jzx*jxy-jzy*jxx, $
    a02: jxy*jyz-jxz*jyy, a12: jxz*jyx-jxx*jyz, a22: jxx*jyy-jxy*jyx}
end

;+
; Procedure:
;     spd_geopack_ta15_setup
;
; Purpose:
;     All quantities of the TA15 model that depend only on the parameter
;     row (Pdyn, IMF By, IMF Bz, coupling index) and the dipole tilt.
;
; Inputs:
;     tb: Table cache. fit: [3, 23] driver fit of the variant.
;     pdyn, by, imf, index, ps: scalars (one row; result fields are scalars
;         and per-term vectors) or [m] vectors (fields are [m] and [m, nt]).
;
; Returns:
;     Structure. Each model parameter is a quadratic function of the
;     coupling index (the 3x23 driver fit of TA_2015_B.f or TA_2015_N.f):
;     a[0:7] source amplitudes (constant + tilt^2 parts of tail, SRC, PRC,
;     Region 1), a[8] amplitude of the tilt-antisymmetric Region 1 mode
;     (times the tilt), a[9] factor of the uniform term [0, IMF By, IMF Bz],
;     a[10:22] source shape parameters.
;-

function spd_geopack_ta15_setup, tb, fit, pdyn, by, imf, index, ps
  compile_opt idl2
  m = n_elements(pdyn)
  one = (m eq 1) ? 1d0 : replicate(1d0, m)
  a = spd_geopack_ta15_rowdot([[one], [index], [index^2]], fit)
  a8 = spd_geopack_ta15_col(a, 8)
  a9 = spd_geopack_ta15_col(a, 9)
  ps2 = ps^2
  w0 = spd_geopack_ta15_col(a, 0) + ps2 * spd_geopack_ta15_col(a, 1)
  w1 = spd_geopack_ta15_col(a, 2) + ps2 * spd_geopack_ta15_col(a, 3)
  w2 = spd_geopack_ta15_col(a, 4) + ps2 * spd_geopack_ta15_col(a, 5)
  w3 = spd_geopack_ta15_col(a, 6) + ps2 * spd_geopack_ta15_col(a, 7)
  tail_power = spd_geopack_ta15_col(a, 10)
  pressure_power = spd_geopack_ta15_col(a, 11)
  shift = spd_geopack_ta15_col(a, 12)
  tail_radius = spd_geopack_ta15_col(a, 13)
  hinge = spd_geopack_ta15_col(a, 14)
  src_scale = spd_geopack_ta15_col(a, 15)
  src_shape = spd_geopack_ta15_col(a, 16)
  prc_scale = spd_geopack_ta15_col(a, 17)
  prc_shape = spd_geopack_ta15_col(a, 18)
  prc_phase = spd_geopack_ta15_col(a, 19)
  colat = spd_geopack_ta15_col(a, 20)
  spread = spd_geopack_ta15_col(a, 21)
  thickness = spd_geopack_ta15_col(a, 22)
  ; Pressure scaling of the magnetospheric size (Lin et al., 2010 exponent).
  scale = (pdyn/2.01d0)^0.194d0

  ; --- Dipole shielding amplitudes ---
  c = tb.dip_coef
  imf5 = imf/5d0
  low2 = abs(imf5)/sqrt(1d0 + c[212]*imf5^2)
  high2 = abs(imf5)/sqrt(1d0 + c[213]*imf5^2)
  low = [[one], [imf5], [low2], [ps2*one], [ps2*imf5], [ps2*low2]]
  high = [[one], [imf5], [high2], [ps2*one], [ps2*imf5], [ps2*high2]]
  amp = spd_geopack_ta15_rowdot(low, reform(c[0:101], 6, 17))
  dip_w1 = -spd_geopack_ta15_cols(amp, 0, 15)
  dip_amp16 = spd_geopack_ta15_col(amp, 16)
  amp = spd_geopack_ta15_rowdot(high, reform(c[102:203], 6, 17))
  if m eq 1 then amp = ps * amp else amp = ((ps*one) # replicate(1d0, 17)) * amp
  dip_w2 = -spd_geopack_ta15_cols(amp, 0, 15)
  dip_image = ps * spd_geopack_ta15_sum(low, c[198:203])

  ; --- Tail: loop radii and power-law amplitudes, shield fit ---
  kk = 0.5d0*dindgen(300)
  if m eq 1 then begin
    loop_radius = tail_radius + shift + kk
    loop_amp = -400d0 * (tail_radius/(loop_radius-shift))^tail_power
  endif else begin
    loop_radius = ((tail_radius + shift) # replicate(1d0, 300)) + spd_geopack_ta15_tm(kk, m, 300)
    loop_amp = -400d0 * ((tail_radius # replicate(1d0, 300))/(loop_radius-(shift # replicate(1d0, 300))))^ $
      (tail_power # replicate(1d0, 300))
  endelse
  t = tb.tail_shield
  b = imf/10d0
  e = tail_power/0.6d0
  s = (shift-1.5d0)/3.5d0
  r = (tail_radius-7d0)/3d0
  mag = abs(b)
  drivers = [[one],[b],[s],[e],[mag],[s^2],[e^2],[b*s],[s*e],[b*e],[b*mag],[s^3],[e^3], $
    [b*s*e],[mag*s],[b*s^2],[s^2*e],[s*e^2],[b*e^2],[mag*e],[r]]
  tsh_w = spd_geopack_ta15_rowdot(drivers, reform(t[0:503],21,24))
  nonlinear = t[510:528]
  norm = [[one], [b], [mag], [r], [s], [e]]
  tsh_ky = spd_geopack_ta15_outer(spd_geopack_ta15_sum(norm, nonlinear[[0,5,6,12,13,14]]), $
    (1L+lindgen(24)/6L))
  tsh_kz = spd_geopack_ta15_outer(spd_geopack_ta15_sum(norm, nonlinear[[1,7,8,15,16,17]]), $
    (1L+lindgen(24) mod 6L))
  tsh_rdisk = 11d0*spd_geopack_ta15_sum([[one], [b], [mag], [r]], nonlinear[[9,3,4,18]])
  amp = spd_geopack_ta15_rowdot([[one],[b],[mag]], reform(t[504:509],3,2))
  tsh_amp0 = spd_geopack_ta15_col(amp, 0)
  tsh_amp1 = spd_geopack_ta15_col(amp, 1)
  tail_strength = (pdyn / 2d0)^pressure_power

  ; --- Symmetric ring current shield (410-element table, 'src' mode) ---
  t = tb.src_shield
  s = (src_scale-1.5d0) / 0.5d0
  e = (src_shape-0.65d0) / 0.15d0
  drivers = [[one], [b], [s], [e], [mag], [s^2], [e^2], [b*s], [s*e], [b*e], [b*mag], [s^3], [e^3], $
    [b*s*e], [mag*s], [b*s^2], [s^2*e], [s*e^2], [b*e^2], [mag*e]]
  src_w = spd_geopack_ta15_rowdot(drivers, reform(t[0:399], 20, 20))
  wave = spd_geopack_ta15_rowmv(reform(t[400:409], 2, 5), [[one], [b], [mag], [s], [e]])
  src_ky = spd_geopack_ta15_outer(spd_geopack_ta15_col(wave, 0), (1L + lindgen(20)/5L))
  src_kz = spd_geopack_ta15_outer(spd_geopack_ta15_col(wave, 1), (1L + lindgen(20) mod 5L))

  ; --- Partial ring current shields ---
  ; Noon-midnight and dawn-dusk modes (245-element tables).
  s = (prc_scale-1.05d0) / 0.35d0
  e = (prc_shape-0.4d0) / 0.2d0
  t = tb.prc_shield_nm
  magq = abs(b) / sqrt(1d0 + t[242]*b^2)
  drivers = [[one], [b], [magq], [e], [s], [s^2], [s^3], [b*s], [magq*s], [b*s^2]]
  nm_w = spd_geopack_ta15_rowdot(drivers, reform(t[0:239], 10, 24))
  nm_ky = spd_geopack_ta15_outer((t[240]+t[243]*s), (1L + lindgen(24)/4L))
  nm_kz = spd_geopack_ta15_outer((t[241]+t[244]*s), (1L + lindgen(24) mod 4L))
  t = tb.prc_shield_dd
  magq = abs(b) / sqrt(1d0 + t[242]*b^2)
  drivers = [[one], [b], [magq], [e], [s], [s^2], [s^3], [b*s], [magq*s], [b*s^2]]
  dd_w = spd_geopack_ta15_rowdot(drivers, reform(t[0:239], 10, 24))
  dd_ky = spd_geopack_ta15_outer((t[240]+t[243]*s), (1L + lindgen(24)/4L))
  dd_kz = spd_geopack_ta15_outer((t[241]+t[244]*s), (1L + lindgen(24) mod 4L))
  ; Axisymmetric mode (410-element table, 'prcs' mode).
  t = tb.prcs_shield
  s = (prc_scale-1d0) / 0.5d0
  e = prc_shape
  drivers = [[one], [b], [s], [e], [mag], [s^2], [e^2], [b*s], [s*e], [b*e], [b*mag], [s^3], [e^3], $
    [b*s*e], [mag*s], [b*s^2], [s^2*e], [s*e^2], [b*e^2], [mag*e]]
  prcs_w = spd_geopack_ta15_rowdot(drivers, reform(t[0:399], 20, 20))
  wave = spd_geopack_ta15_rowmv(reform(t[400:409], 2, 5), [[one], [b], [mag], [s], [e]])
  prcs_ky = spd_geopack_ta15_outer(spd_geopack_ta15_col(wave, 0), (1L + lindgen(20)/5L))
  prcs_kz = spd_geopack_ta15_outer(spd_geopack_ta15_col(wave, 1), (1L + lindgen(20) mod 5L))

  ; --- Region 1 shields: regular and tilt-antisymmetric tables ---
  p = ps / 0.6d0
  b7 = imf / 7d0
  t = (colat-0.215d0) / 0.085d0
  s = (spread-0.18d0) / 0.07d0
  p2 = p^2
  terms = [[one], [b7], [t], [s], [abs(b7)], [t^2], [s^2], [b7*t], [t*s], [b7*s]]
  if m eq 1 then drivers = [[terms], [terms * p2]] else drivers = [[terms], [terms * (p2 # replicate(1d0, 10))]]
  wavev = [[one], [b7], [abs(b7)], [t], [s]]
  iy = 1L + lindgen(15)/5L
  iz = 1L + lindgen(15) mod 5L
  for k = 0L, 1L do begin
    table = (k eq 0) ? tb.r1_regular : tb.r1_antisymmetric
    weights = spd_geopack_ta15_rowdot(drivers, reform(table[0:599], 20, 30))
    wave = spd_geopack_ta15_rowdot(wavev, reform(table[600:619], 5, 4))
    oky = spd_geopack_ta15_outer(spd_geopack_ta15_col(wave, 0), iy)
    okz = spd_geopack_ta15_outer(spd_geopack_ta15_col(wave, 1), iz)
    eky = spd_geopack_ta15_outer(spd_geopack_ta15_col(wave, 2), iy)
    ekz = spd_geopack_ta15_outer(spd_geopack_ta15_col(wave, 3), iz)
    r1 = {oky: oky, okz: okz, okx: sqrt(oky^2 + okz^2), ow: spd_geopack_ta15_cols(weights, 0, 14), $
      eky: eky, ekz: ekz, ekx: sqrt(eky^2 + ekz^2), ew: spd_geopack_ta15_cols(weights, 15, 29)}
    if k eq 0 then reg = r1 else anti = r1
  endfor

  ; --- Warping coefficients and Region 1 wires ---
  if m eq 1 then begin
    warp = tb.warp_fit[0:8] + (imf/5d0)*tb.warp_fit[9:17] + (hinge/8d0-1d0)*tb.warp_fit[18:26]
  endif else begin
    warp = spd_geopack_ta15_tm(tb.warp_fit[0:8], m, 9) + $
      ((imf/5d0) # replicate(1d0, 9))*spd_geopack_ta15_tm(tb.warp_fit[9:17], m, 9) + $
      ((hinge/8d0-1d0) # replicate(1d0, 9))*spd_geopack_ta15_tm(tb.warp_fit[18:26], m, 9)
  endelse
  wires = spd_geopack_ta15_wires(tb.wire_const, colat, spread, ps)

  ; Harmonic shielding expansions, grouped by evaluation point (see
  ; spd_geopack_ta15_harm_group). Group A at the compressed GSM point:
  ; dipole perpendicular and parallel, Region 1 regular odd/even and
  ; antisymmetric odd/even. Group B at the warped point: tail, SRC, PRC
  ; noon-midnight, dawn-dusk and axisymmetric.
  ga = tb.group_a
  nl = ga.nl
  group_a = {nl: nl, ns: ga.ns, gather: ga.gather, zgather: 1b, $
    ky: spd_geopack_ta15_concat(nl, m, tb.dip_perp_ky, tb.dip_par_ky, reg.oky, reg.eky, anti.oky, anti.eky), $
    kz: spd_geopack_ta15_concat(nl, m, tb.dip_perp_kz, tb.dip_par_kz, reg.okz, reg.ekz, anti.okz, anti.ekz), $
    kx: spd_geopack_ta15_concat(nl, m, tb.dip_perp_kx, tb.dip_par_kx, reg.okx, reg.ekx, anti.okx, anti.ekx), $
    w: spd_geopack_ta15_concat(nl, m, dip_w1, dip_w2, reg.ow, reg.ew, anti.ow, anti.ew)}
  gb = tb.group_b
  tsh_kx = sqrt(tsh_ky^2 + tsh_kz^2)
  src_kx = sqrt(src_ky^2 + src_kz^2)
  nm_kx = sqrt(nm_ky^2 + nm_kz^2)
  dd_kx = sqrt(dd_ky^2 + dd_kz^2)
  prcs_kx = sqrt(prcs_ky^2 + prcs_kz^2)
  nl = gb.nl
  group_b = {nl: nl, ns: gb.ns, gather: gb.gather, zgather: 0b, $
    ky: spd_geopack_ta15_concat(nl, m, tsh_ky, src_ky, nm_ky, dd_ky, prcs_ky), $
    kz: spd_geopack_ta15_concat(nl, m, tsh_kz, src_kz, nm_kz, dd_kz, prcs_kz), $
    kx: spd_geopack_ta15_concat(nl, m, tsh_kx, src_kx, nm_kx, dd_kx, prcs_kx), $
    w: spd_geopack_ta15_concat(nl, m, tsh_w, src_w, nm_w, dd_w, prcs_w)}

  return, {w0: w0, w1: w1, w2: w2, w3: w3, a8: a8, a9: a9, scale: scale, ps: ps, $
    group_a: group_a, group_b: group_b, $
    dip_amp16: dip_amp16, dip_image: dip_image, $
    shift: shift, thickness: thickness, loop_radius: loop_radius, loop_amp: loop_amp, $
    loop_4r: 4d0*loop_radius, loop_m4r: -4d0*loop_radius, loop_8r: 8d0*loop_radius, $
    tsh_rdisk: tsh_rdisk, tsh_amp0: tsh_amp0, tsh_amp1: tsh_amp1, tail_strength: tail_strength, $
    src_shape: src_shape, src_scale: src_scale, $
    prc_shape: prc_shape, prc_scale: prc_scale, prc_w0: -cos(prc_phase), prc_w1: sin(prc_phase), $
    r1_p: p, $
    hinge: hinge, warp: warp, wires: wires, tilt_cos: cos(ps), tilt_sin: sin(ps)}
end

;+
; Function:
;     spd_geopack_ta15_tables
;
; Purpose:
;     Read all TA15 coefficient tables once and derive the constant
;     quantities used by the evaluation. All tables are read before any is
;     published, so a failed read (for example a missing file) leaves no
;     partial cache and the next call retries the whole load.
;-

function spd_geopack_ta15_tables
  compile_opt idl2
  common spd_geopack_ta15_table_cache, tables
  if n_elements(tables) ne 0 then return, tables
  fit_b = spd_geopack_model_coeff('ta15b_driver_fit', [3L, 23L], /zero_based)
  fit_n = spd_geopack_model_coeff('ta15n_driver_fit', [3L, 23L], /zero_based)
  r1_regular = spd_geopack_model_coeff('ta15_r1_r_shld_a', 620, /zero_based)
  r1_antisymmetric = spd_geopack_model_coeff('ta15_r1_a_shld_a', 620, /zero_based)
  dip = spd_geopack_model_coeff('ta15_dipole_shield_a', 216, /zero_based)
  tail_shield = spd_geopack_model_coeff('ta15_tail15_shld_a', 529, /zero_based)
  src_shield = spd_geopack_model_coeff('ta15_src_shld_a', 410, /zero_based)
  src_axis = spd_geopack_model_coeff('ta15_src_axisymmetric_fit', 22L, /zero_based)
  abr = spd_geopack_model_coeff('ta15_prc_abr', 56L, /zero_based)
  abt = spd_geopack_model_coeff('ta15_prc_abt', 56L, /zero_based)
  shield_nm = spd_geopack_model_coeff('ta15_prc_shld_nm_a', 245, /zero_based)
  shield_dd = spd_geopack_model_coeff('ta15_prc_shld_dd_a', 245, /zero_based)
  shield_axis = spd_geopack_model_coeff('ta15_prcs_shld_a', 410, /zero_based)
  prcs_axis = spd_geopack_model_coeff('ta15_prcs_axisymmetric_fit', 22L, /zero_based)
  radii = spd_geopack_model_coeff('ta15_r1_fac_r_rr', 15, /zero_based)
  warp_fit = spd_geopack_model_coeff('ta15_deform_xz_yz_a', 27, /zero_based)
  abr[47:49] *= abr[35]
  abt[47:49] *= abt[35]
  ; Unpacked profile parameters for spd_geopack_ta15_quad2 (the amp
  ; rows are the columns of reform(a[0:17], 3, 6)).
  qr = list()
  foreach a, list(abr, abt) do begin
    amp = reform(a[0:17], 3, 6)
    qr.add, {center: a[44:46], powers: 2d0*a[33:34], amp0: reform(amp[0, *]), $
      amp1: reform(amp[1, *]), amp2: reform(amp[2, *]), radial_pow: a[[22,24,26,28,30,32]], $
      radial_scale: a[[21,23,25,27,29,31]], z_scale: a[38:43], z_pow: a[50:55]}
  endforeach
  ; Softened-loop polynomials: f(p) = A(p) - ln(p) B(p) and the derivative
  ; coefficients of A and B (POLY(p, a[1:4]*(1+dindgen(4)))).
  ; Coefficients A0-A4, B0-B4 of the DATA statements in TAIL15_UNSHIELDED
  ; and SPREAD_LOOP_B of TA_2015_B.for / TA_2015_N.for. Fix: A4 is
  ; 0.7165072182D-01 there (this port had 0.07165072189). On the loop axis
  ; (p -> 1) A(1) - the sum A0+...+A4 - is only about -6e-8, so the f/r
  ; term near the axis of the tail and ring current loops is sensitive to
  ; the last digits of A4 (up to ~2e-5 nT; elsewhere < 1e-9 nT).
  la = [-0.3068451808d0,-0.006047641772d0,0.05689361754d0,0.184348423d0,0.07165072182d0]
  lb = [ 0.2499990832d0, 0.3119753229d0, 0.2950446164d0,0.1672154523d0,0.02133127189d0]
  loop_poly = {a: la, b: lb, da: la[1:4]*(1d0+dindgen(4)), db: lb[1:4]*(1d0+dindgen(4))}
  ; Region 1 wires: the parts of the filament geometry that do not depend
  ; on the parameters (spd_geopack_ta15_wires). Wires are flattened with
  ; the radius varying fastest; wires 25-49 are the southern ones.
  nw = 15L * 50L
  index = lindgen(nw)
  shell = index mod 15L
  wire = index / 15L
  wradius = radii[shell]
  longitude = (2d0 * !dpi / 25d0) * (0.5d0 + wire mod 25L)
  outer = where(shell ne 0L)
  start = where(shell lt 14L)
  finish = start + 1L
  r_outer = wradius[outer]
  width = 0.08d0 * wradius*sqrt(wradius)
  wc = {nw: nw, outer: outer, start: start, finish: finish, south: wire ge 25L, $
    radius: wradius, r_outer: r_outer, r3m1: r_outer*r_outer*r_outer - 1d0, $
    sin_half2: sin(longitude / 2d0)^2, cos_lon: cos(longitude), sin_lon: sin(longitude), $
    w0: width[start], weight: (1000d0/63.712d0) * (!dpi/25d0) * sin(longitude[start]), $
    w00: width[start]*width[start], w11: width[finish]*width[finish], $
    w01: width[start]*width[finish]}
  ; One-point Jacobian of the warping map (spd_geopack_ta15_deform_map):
  ; entry j = direction + 3*component of the 3x3 Jacobian uses stencil
  ; points offset[direction] + 0..3 of that component (13 per component);
  ; DIR selects the step of the direction. Cofactor k + 3*col is
  ; a[k1]*b[k2] - b[k1]*a[k2] with (a, b) = (jy, jz), (jz, jx), (jx, jy)
  ; for col = 0, 1, 2 and (k1, k2) = (1, 2), (2, 0), (0, 1) for k = 0, 1, 2.
  jd = lindgen(9) mod 3
  jc = lindgen(9) / 3
  i0 = ([1L, 5L, 9L])[jd] + 13L*jc
  da = ([1L, 2L, 0L])[jc]
  db = ([2L, 0L, 1L])[jc]
  k1 = ([1L, 2L, 0L])[jd]
  k2 = ([2L, 0L, 1L])[jd]
  deform_index = {i0: i0, i1: i0+1L, i2: i0+2L, i3: i0+3L, dir: jd, $
    a1: da + 3L*k1, b2: db + 3L*k2, b1: db + 3L*k1, a2: da + 3L*k2}
  ; Dipole shield: fixed wave numbers and image dipoles.
  ix = lindgen(16)/4L
  iz = lindgen(16) mod 4L
  perpendicular = dip[204:207]
  parallel = dip[208:211]
  pky = perpendicular[ix]
  pkz = perpendicular[iz]
  qky = parallel[ix]
  qkz = parallel[iz]
  ; Grouped harmonic expansions (spd_geopack_ta15_harm_group): the index
  ; that picks sin or cos of the coordinate whose parity differs.
  ; Group A (16 terms per expansion): Z parity even (cosine) for the
  ; dipole parallel and both Region 1 even expansions.
  gather_a = lindgen(16*6)
  for k = 1L, 5L, 2L do gather_a[16*k:16*k+15] += 16*6
  ; Group B (24 terms per expansion): Y parity odd (sine) for the
  ; dawn-dusk PRC shield (expansion 3).
  gather_b = lindgen(24*5)
  gather_b[24*3:24*3+23] += 24*5
  tables = {group_a: {nl: 16L, ns: 6L, gather: gather_a}, $
    group_b: {nl: 24L, ns: 5L, gather: gather_b}, $
    fit_b: fit_b, fit_n: fit_n, r1_regular: r1_regular, r1_antisymmetric: r1_antisymmetric, $
    dip_coef: dip, dip_perp_ky: pky, dip_perp_kz: pkz, dip_perp_kx: sqrt(pky^2 + pkz^2), $
    dip_par_ky: qky, dip_par_kz: qkz, dip_par_kx: sqrt(qky^2 + qkz^2), $
    dip_shift: [20d0*dip[214], 20d0*dip[215]], $
    dip_axis0: [sin(0d0), cos(0d0)], dip_axis1: [sin(!dpi/2d0), cos(!dpi/2d0)], $
    ; One-point routines: both image dipoles and the four tail images
    ; as vectors (spd_geopack_ta15_eval1).
    dip_ax: [sin(0d0), sin(!dpi/2d0)], dip_az: [cos(0d0), cos(!dpi/2d0)], $
    tail_disk_x4: 20d0*tail_shield[510+[10, 10, 11, 11]], tail_disk_z4: [-50d0, 50d0, -70d0, 70d0], $
    tail_shield: tail_shield, tail_disk_x: [20d0*tail_shield[510+10], 20d0*tail_shield[510+11]], $
    src_shield: src_shield, src_fit: src_axis[0:7], src_mode0: src_axis[8:14], src_mode1: src_axis[15:21], $
    prc_abr: abr, prc_abt: abt, prc_qr: qr[0], prc_qt: qr[1], prc_shield_nm: shield_nm, prc_shield_dd: shield_dd, $
    prcs_shield: shield_axis, prcs_fit: prcs_axis[0:7], prcs_mode0: prcs_axis[8:14], prcs_mode1: prcs_axis[15:21], $
    wire_const: wc, deform_index: deform_index, warp_fit: warp_fit, loop_poly: loop_poly}
  return, tables
end

;+
; Procedure:
;     spd_geopack_ta15_tilt_apply
;
; Purpose:
;     Apply the flux-preserving warping map to an untilted source field:
;     [ux,uy,uz] # area (a three-term vector # matrix product, which IDL
;     sums sequentially). AREA is a structure of [nc] entries; rows listed
;     in FLAT (zero tilt) keep the untilted field.
;-

pro spd_geopack_ta15_tilt_apply, nc, warped, area, flat, nflat, ux, uy, uz, vx, vy, vz
  compile_opt idl2
  if ~warped then begin
    vx = ux & vy = uy & vz = uz
    return
  endif
  vx = ux*area.a00 + uy*area.a10 + uz*area.a20
  vy = ux*area.a01 + uy*area.a11 + uz*area.a21
  vz = ux*area.a02 + uy*area.a12 + uz*area.a22
  if nflat gt 0 then begin
    vx[flat] = ux[flat]
    vy[flat] = uy[flat]
    vz[flat] = uz[flat]
  endif
end

;+
; Procedure:
;     spd_geopack_ta15_sources
;
; Purpose:
;     Several points: add the warped tail, SRC and PRC fields, weighted by
;     the source amplitudes, to fx, fy, fz (in that order). GX, GY, GZ are
;     the [nc, 5] harmonic shields of group B. PRE: use the expanded tail
;     loop arrays of spd_geopack_ta15_expand.
;-

pro spd_geopack_ta15_sources, s, tb, nc, warped, area, flat, nflat, mx, my, mz, gx, gy, gz, $
  fx, fy, fz, pre
  compile_opt idl2
  common spd_geopack_ta15_expanded, e_ga_ky, e_ga_kz, e_ga_kx, e_ga_w, e_gb_ky, e_gb_kz, e_gb_kx, $
    e_gb_w, e_lrad, e_l4r, e_lm4r, e_l8r, e_lamp, e_wx, e_wy, e_wz, e_wdx, e_wdy, e_wdz, e_w00, $
    e_w11, e_w01, e_weight
  if pre then begin
    spd_geopack_ta15_tail_core, s, nc, mx, my, mz, tb, gx[*, 0], gy[*, 0], gz[*, 0], $
      e_lrad, e_l4r, e_lm4r, e_l8r, e_lamp, ux, uy, uz
  endif else begin
    spd_geopack_ta15_tail, s, nc, mx, my, mz, tb, gx[*, 0], gy[*, 0], gz[*, 0], ux, uy, uz
  endelse
  spd_geopack_ta15_tilt_apply, nc, warped, area, flat, nflat, ux, uy, uz, vx, vy, vz
  w = s.w0
  fx = fx + w * vx
  fy = fy + w * vy
  fz = fz + w * vz
  spd_geopack_ta15_src, s, nc, mx, my, mz, tb, gx[*, 1], gy[*, 1], gz[*, 1], ux, uy, uz
  spd_geopack_ta15_tilt_apply, nc, warped, area, flat, nflat, ux, uy, uz, vx, vy, vz
  w = s.w1
  fx = fx + w * vx
  fy = fy + w * vy
  fz = fz + w * vz
  spd_geopack_ta15_prc, s, nc, mx, my, mz, tb, gx[*, 2:4], gy[*, 2:4], gz[*, 2:4], ux, uy, uz
  spd_geopack_ta15_tilt_apply, nc, warped, area, flat, nflat, ux, uy, uz, vx, vy, vz
  w = s.w2
  fx = fx + w * vx
  fy = fy + w * vy
  fz = fz + w * vz
end

;+
; Procedure:
;     spd_geopack_ta15_eval
;
; Purpose:
;     External TA15 field at NC points for one setup S (shared by all points
;     or one row per point): dipole shield plus IMF penetration, the warped
;     tail, SRC and PRC, and the Region 1 currents with their shields.
;
; Inputs:
;     s: Setup structure. tb: Table cache. nc: number of points (nc >= 2;
;         one point is evaluated by spd_geopack_ta15_eval1).
;     ps: dipole tilt (scalar or [nc]). by, imf: IMF By and Bz.
;     x, y, z: [nc] GSM positions (Earth radii).
;     pre: 1 to use the arrays expanded by spd_geopack_ta15_expand for this
;         setup and NC, 0 to expand the per-term vectors here.
;-

pro spd_geopack_ta15_eval, s, tb, nc, ps, by, imf, x, y, z, bx, by_out, bz, pre
  compile_opt idl2
  common spd_geopack_ta15_expanded, e_ga_ky, e_ga_kz, e_ga_kx, e_ga_w, e_gb_ky, e_gb_kz, e_gb_kx, $
    e_gb_w, e_lrad, e_l4r, e_lm4r, e_l8r, e_lamp, e_wx, e_wy, e_wz, e_wdx, e_wdy, e_wdz, e_w00, $
    e_w11, e_w01, e_weight
  scale = s.scale
  rx = x * scale
  ry = y * scale
  rz = z * scale
  ; Harmonic expansions at the compressed point: dipole shield (0, 1) and
  ; Region 1 shields (2-5). The dipole shield uses the same compression.
  if pre then begin
    spd_geopack_ta15_harm_core, nc, rx, ry, rz, e_ga_ky, e_ga_kz, e_ga_kx, e_ga_w, $
      tb.group_a.gather, 16L, 6L, 1b, hx, hy, hz
  endif else begin
    spd_geopack_ta15_harm_group, nc, rx, ry, rz, s.group_a, hx, hy, hz
  endelse
  spd_geopack_ta15_dipole_shield, s, nc, rx, ry, rz, tb, hx[*, 0], hy[*, 0], hz[*, 0], $
    hx[*, 1], hy[*, 1], hz[*, 1], dx, dy, dz
  a9 = s.a9
  fx = dx + a9 * 0d0
  fy = dy + a9 * by
  fz = dz + a9 * imf

  ; Tail, symmetric and partial ring currents, each tilted and warped.
  ; Rows with zero tilt use the untilted sources directly.
  area = 0
  flat = where(ps eq 0d0, nflat, ncomplement=ntilted)
  warped = ntilted gt 0
  if warped then begin
    spd_geopack_ta15_deform_map, s, tb, nc, ps, rx, ry, rz, mx, my, mz, area
    if nflat gt 0 then begin
      mx[flat] = rx[flat]
      my[flat] = ry[flat]
      mz[flat] = rz[flat]
    endif
  endif else begin
    mx = rx & my = ry & mz = rz
  endelse
  ; Harmonic shields of the untilted sources at the warped point: tail (0),
  ; SRC (1), PRC noon-midnight (2), dawn-dusk (3), axisymmetric (4).
  if pre then begin
    spd_geopack_ta15_harm_core, nc, mx, my, mz, e_gb_ky, e_gb_kz, e_gb_kx, e_gb_w, $
      tb.group_b.gather, 24L, 5L, 0b, gx, gy, gz
  endif else begin
    spd_geopack_ta15_harm_group, nc, mx, my, mz, s.group_b, gx, gy, gz
  endelse
  spd_geopack_ta15_sources, s, tb, nc, warped, area, flat, nflat, mx, my, mz, gx, gy, gz, $
    fx, fy, fz, pre

  ; Region 1 field-aligned currents: regular (odd + p*even shields) and
  ; tilt-antisymmetric (p*odd + even shields) modes.
  if pre then begin
    spd_geopack_ta15_fac_core, s, nc, rx, ry, rz, e_wx, e_wy, e_wz, e_wdx, e_wdy, e_wdz, $
      e_w00, e_w11, e_w01, e_weight, s.wires.w0, cx, cy, cz, ax, ay, az
  endif else begin
    spd_geopack_ta15_fac, s, nc, rx, ry, rz, cx, cy, cz, ax, ay, az
  endelse
  p = s.r1_p
  ox = hx[*, 2] & oy = hy[*, 2] & oz = hz[*, 2]
  ex = hx[*, 3] & ey = hy[*, 3] & ez = hz[*, 3]
  f = scale * s.w3
  fx = fx + f * (cx + (ox + p*ex))
  fy = fy + f * (cy + (oy + p*ey))
  fz = fz + f * (cz + (oz + p*ez))
  ox = hx[*, 4] & oy = hy[*, 4] & oz = hz[*, 4]
  ex = hx[*, 5] & ey = hy[*, 5] & ez = hz[*, 5]
  f = scale * (ps * s.a8)
  bx = fx + f * (ax + (p*ox + ex))
  by_out = fy + f * (ay + (p*oy + ey))
  bz = fz + f * (az + (p*oz + ez))
end

;+
; Procedure:
;     spd_geopack_ta15_expand
;
; Purpose:
;     For a call with many points and one parameter row: expand the
;     per-term vectors of the one-row setup S that the evaluation of NC
;     points needs as [NC, nterms] arrays (harmonic groups, tail loops,
;     Region 1 wires) once, into the common block spd_geopack_ta15_expanded,
;     instead of once per chunk. spd_geopack_ta15_eval uses them when its
;     PRE argument is set (passing them by reference, without copies). The
;     values are those of spd_geopack_ta15_tm (REBIN /SAMPLE copies the
;     elements), so the results do not change.
;-

pro spd_geopack_ta15_expand, s, nc
  compile_opt idl2
  common spd_geopack_ta15_expanded, e_ga_ky, e_ga_kz, e_ga_kx, e_ga_w, e_gb_ky, e_gb_kz, e_gb_kx, $
    e_gb_w, e_lrad, e_l4r, e_lm4r, e_l8r, e_lamp, e_wx, e_wy, e_wz, e_wdx, e_wdy, e_wdz, e_w00, $
    e_w11, e_w01, e_weight
  g = s.group_a
  nt = g.nl*g.ns
  e_ga_ky = spd_geopack_ta15_tm(g.ky, nc, nt)
  e_ga_kz = spd_geopack_ta15_tm(g.kz, nc, nt)
  e_ga_kx = spd_geopack_ta15_tm(g.kx, nc, nt)
  e_ga_w = spd_geopack_ta15_tm(g.w, nc, nt)
  g = s.group_b
  nt = g.nl*g.ns
  e_gb_ky = spd_geopack_ta15_tm(g.ky, nc, nt)
  e_gb_kz = spd_geopack_ta15_tm(g.kz, nc, nt)
  e_gb_kx = spd_geopack_ta15_tm(g.kx, nc, nt)
  e_gb_w = spd_geopack_ta15_tm(g.w, nc, nt)
  nt = 300L
  e_lrad = spd_geopack_ta15_tm(s.loop_radius, nc, nt)
  e_l4r = spd_geopack_ta15_tm(s.loop_4r, nc, nt)
  e_lm4r = spd_geopack_ta15_tm(s.loop_m4r, nc, nt)
  e_l8r = spd_geopack_ta15_tm(s.loop_8r, nc, nt)
  e_lamp = spd_geopack_ta15_tm(s.loop_amp, nc, nt)
  w = s.wires
  nt = 700L
  e_wx = spd_geopack_ta15_tm(w.x, nc, nt)
  e_wy = spd_geopack_ta15_tm(w.y, nc, nt)
  e_wz = spd_geopack_ta15_tm(w.z, nc, nt)
  e_wdx = spd_geopack_ta15_tm(w.dx, nc, nt)
  e_wdy = spd_geopack_ta15_tm(w.dy, nc, nt)
  e_wdz = spd_geopack_ta15_tm(w.dz, nc, nt)
  e_w00 = spd_geopack_ta15_tm(w.w00, nc, nt)
  e_w11 = spd_geopack_ta15_tm(w.w11, nc, nt)
  e_w01 = spd_geopack_ta15_tm(w.w01, nc, nt)
  e_weight = spd_geopack_ta15_tm(w.weight, nc, nt)
end

;+
; One-point evaluation (field-line tracing)
; ----------------------------------------
; A call with one point and one parameter row goes through the routines
; below instead of spd_geopack_ta15_setup and spd_geopack_ta15_eval. They
; compute the same field with the same IDL operations, so the result is
; identical bit for bit; they differ only in how the data are held:
;     - At one point, the cost is dominated by the number of IDL operations
;       and by structure access (every access to a structure field costs
;       about as much as an arithmetic operation, and fields holding arrays
;       are copied). The constants of the tables and the per-row setup are
;       therefore kept as plain variables in common blocks:
;       spd_geopack_ta15_k1, _kq and _kw (constants from the table cache,
;       filled once by spd_geopack_ta15_point_init), spd_geopack_ta15_p1
;       (the setup of the cached parameter row, filled by
;       spd_geopack_ta15_setup1) and spd_geopack_ta15_point_wires (Region 1
;       wire geometry, spd_geopack_ta15_wires1).
;     - Quantities that are scalars at one point are computed with scalar
;       arithmetic (cheaper than short vectors); per-row products such as
;       scale^3 or 2*hinge are computed once in the setup.
;-

;+
; Procedure:
;     spd_geopack_ta15_point_init
;
; Purpose:
;     Copy the table constants used by the one-point routines into the
;     common blocks spd_geopack_ta15_k1, _kq and _kw, and the constant parts
;     of the Region 1 wire geometry into spd_geopack_ta15_point_wires. Done
;     once per session (the table cache never changes).
;-

pro spd_geopack_ta15_point_init, tb
  compile_opt idl2
  common spd_geopack_ta15_k1, k_dip_ax, k_dip_az, k_dip_shift, k_la0, k_la1, k_la2, k_la3, k_la4, $
    k_lb0, k_lb1, k_lb2, k_lb3, k_lb4, k_da0, k_da1, k_da2, k_da3, k_db0, k_db1, k_db2, k_db3, $
    k_disk_x4, k_disk_z4, k_sfit, k_pfit, k_smode0, k_smode1, k_pmode0, k_pmode1, $
    k_di_i0, k_di_i1, k_di_i2, k_di_i3, k_di_dir, k_di_a1, k_di_b2, k_di_b1, k_di_a2, $
    k_ga_gi, k_gb_gi, k_dpky, k_dpkz, k_dpkx, k_dqky, k_dqkz, k_dqkx
  common spd_geopack_ta15_kq, q_center6, q_a18, q_a19, q_a20, q_a37, q_expo12, q_idx12, $
    q_w6idx, q_powers4, q_l0idx, q_l1idx, q_amp0, q_amp1, q_amp2, q_rpow, q_rscale, q_zscale, $
    q_zpow, q_rpow_r, q_zpow_r, q_powers_t, q_amp0_t, q_amp1_t, q_amp2_t, q_zpow_t
  common spd_geopack_ta15_kw, kw_nw, kw_outer, kw_south, kw_start, kw_finish, kw_sin_half2, $
    kw_cos_lon, kw_sin_lon, kw_r_outer, kw_r3m1, kw_radius
  common spd_geopack_ta15_point_wires, wx, wy, wz, wdx, wdy, wdz, w00, w11, w01, weight, w0
  if n_elements(k_dip_ax) ne 0 then return
  pc = tb.loop_poly
  k_la0 = pc.a[0] & k_la1 = pc.a[1] & k_la2 = pc.a[2] & k_la3 = pc.a[3] & k_la4 = pc.a[4]
  k_lb0 = pc.b[0] & k_lb1 = pc.b[1] & k_lb2 = pc.b[2] & k_lb3 = pc.b[3] & k_lb4 = pc.b[4]
  k_da0 = pc.da[0] & k_da1 = pc.da[1] & k_da2 = pc.da[2] & k_da3 = pc.da[3]
  k_db0 = pc.db[0] & k_db1 = pc.db[1] & k_db2 = pc.db[2] & k_db3 = pc.db[3]
  k_dip_az = tb.dip_az
  k_dip_shift = tb.dip_shift
  k_disk_x4 = tb.tail_disk_x4
  k_disk_z4 = tb.tail_disk_z4
  k_sfit = tb.src_fit
  k_pfit = tb.prcs_fit
  k_smode0 = tb.src_mode0
  k_smode1 = tb.src_mode1
  k_pmode0 = tb.prcs_mode0
  k_pmode1 = tb.prcs_mode1
  di = tb.deform_index
  k_di_i0 = di.i0 & k_di_i1 = di.i1 & k_di_i2 = di.i2 & k_di_i3 = di.i3 & k_di_dir = di.dir
  k_di_a1 = di.a1 & k_di_b2 = di.b2 & k_di_b1 = di.b1 & k_di_a2 = di.a2
  k_ga_gi = tb.group_a.gather
  k_gb_gi = tb.group_b.gather
  k_dpky = tb.dip_perp_ky & k_dpkz = tb.dip_perp_kz & k_dpkx = tb.dip_perp_kx
  k_dqky = tb.dip_par_ky & k_dqkz = tb.dip_par_kz & k_dqkx = tb.dip_par_kx
  ; Partial ring current profiles (spd_geopack_ta15_quad2): the radial
  ; (ABR) and polar (ABT) fits side by side, 6 terms each.
  ar = tb.prc_abr
  at = tb.prc_abt
  qr = tb.prc_qr
  qt = tb.prc_qt
  q_center6 = [qr.center, qt.center]
  q_a18 = [ar[18], at[18]]
  q_a19 = [ar[19], at[19]]
  q_a20 = [ar[20], at[20]]
  q_a37 = [ar[37], at[37]]
  ; Exponents (and slope factors) of terms 1-5; term 0 is 1^0 = 1.
  q_expo12 = [0d0, ar[[47, 36, 48, 49, 35]], 0d0, at[[47, 36, 48, 49, 35]]]
  ; Peak used by each term in [1, peak(r), peak(t)]: 0, 1, 2, 1, 1, 3.
  q_idx12 = [0L, 1, 2, 1, 1, 3, 0, 4, 5, 4, 4, 6]
  q_w6idx = [0L, 0, 0, 1, 1, 1]
  q_powers4 = [qr.powers, qt.powers]
  q_l0idx = [replicate(0L, 6), replicate(2L, 6)]
  q_l1idx = [replicate(1L, 6), replicate(3L, 6)]
  q_amp0 = [qr.amp0, qt.amp0]
  q_amp1 = [qr.amp1, qt.amp1]
  q_amp2 = [qr.amp2, qt.amp2]
  q_rpow = [qr.radial_pow, qt.radial_pow]
  q_rscale = [qr.radial_scale, qt.radial_scale]
  q_zscale = [qr.z_scale, qt.z_scale]
  q_zpow = [qr.z_pow, qt.z_pow]
  q_rpow_r = qr.radial_pow
  q_zpow_r = qr.z_pow
  q_powers_t = qt.powers
  q_amp0_t = qt.amp0
  q_amp1_t = qt.amp1
  q_amp2_t = qt.amp2
  q_zpow_t = qt.z_pow
  wc = tb.wire_const
  kw_nw = wc.nw & kw_outer = wc.outer & kw_south = wc.south & kw_start = wc.start
  kw_finish = wc.finish & kw_sin_half2 = wc.sin_half2 & kw_cos_lon = wc.cos_lon
  kw_sin_lon = wc.sin_lon & kw_r_outer = wc.r_outer & kw_r3m1 = wc.r3m1 & kw_radius = wc.radius
  w0 = wc.w0 & weight = wc.weight & w00 = wc.w00 & w11 = wc.w11 & w01 = wc.w01
  ; Set last: it marks the initialization as complete.
  k_dip_ax = tb.dip_ax
end

;+
; Procedure:
;     spd_geopack_ta15_wires1
;
; Purpose:
;     Region 1 wire geometry for one parameter row (the one-row branch of
;     spd_geopack_ta15_wires), stored as the segment start points and
;     directions in the common block spd_geopack_ta15_point_wires.
;-

pro spd_geopack_ta15_wires1, colat, spread, tilt
  compile_opt idl2
  common spd_geopack_ta15_kw, kw_nw, kw_outer, kw_south, kw_start, kw_finish, kw_sin_half2, $
    kw_cos_lon, kw_sin_lon, kw_r_outer, kw_r3m1, kw_radius
  common spd_geopack_ta15_point_wires, wx, wy, wz, wdx, wdy, wdz, w00, w11, w01, weight, w0
  outer = kw_outer
  foot = colat + spread * kw_sin_half2
  foot = foot + kw_south * (!dpi - 2d0 * foot) - 0.07d0 * tilt * kw_cos_lon
  ; All filaments begin at the origin. On the outer shells, rescale the
  ; denominator by sin(foot)^6 to evaluate polar footpoints without division.
  r = kw_r_outer
  sf = abs(sin(foot[outer]))
  sf2 = sf*sf
  denominator = 1d0 + kw_r3m1*sf2*sf2*sf2
  sine = dblarr(kw_nw)
  sine[outer] = (sf*sqrt(r / denominator^(1d0/3d0))) < 1d0
  angle = asin(sine)
  rho = r*sine[outer]/8d0
  rho2 = rho*rho
  warp = 8d0 * tan(tilt) * (sqrt(sqrt(1d0 + rho2*rho2)) - 1d0)
  angle = angle + kw_south * (!dpi - 2d0*angle)
  angle[outer] += warp * sine[outer] / r
  rsin = kw_radius * sin(angle)
  ax = rsin * kw_cos_lon
  ay = rsin * kw_sin_lon
  az = kw_radius * cos(angle)
  wx = ax[kw_start]
  wy = ay[kw_start]
  wz = az[kw_start]
  wdx = ax[kw_finish]-wx
  wdy = ay[kw_finish]-wy
  wdz = az[kw_finish]-wz
end

;+
; Procedure:
;     spd_geopack_ta15_setup1
;
; Purpose:
;     The one-row branch of spd_geopack_ta15_setup (same expressions, hence
;     the same bits), storing the results as plain variables in the common
;     block spd_geopack_ta15_p1 (prefix p_) and the Region 1 wires in
;     spd_geopack_ta15_point_wires. Products that the evaluation formed
;     from setup values in every call (scale^3, the powers of the hinging
;     distance, sin and cos of the tilt, the image disk radius) are formed
;     here once.
;
; Inputs:
;     tb: Table cache. fit: [3, 23] driver fit of the variant.
;     pdyn, by, imf, index, ps: Pdyn, IMF By, IMF Bz, coupling index and
;         dipole tilt (double scalars).
;-

pro spd_geopack_ta15_setup1, tb, fit, pdyn, by, imf, index, ps
  compile_opt idl2
  common spd_geopack_ta15_k1, k_dip_ax, k_dip_az, k_dip_shift, k_la0, k_la1, k_la2, k_la3, k_la4, $
    k_lb0, k_lb1, k_lb2, k_lb3, k_lb4, k_da0, k_da1, k_da2, k_da3, k_db0, k_db1, k_db2, k_db3, $
    k_disk_x4, k_disk_z4, k_sfit, k_pfit, k_smode0, k_smode1, k_pmode0, k_pmode1, $
    k_di_i0, k_di_i1, k_di_i2, k_di_i3, k_di_dir, k_di_a1, k_di_b2, k_di_b1, k_di_a2, $
    k_ga_gi, k_gb_gi, k_dpky, k_dpkz, k_dpkx, k_dqky, k_dqkz, k_dqkx
  common spd_geopack_ta15_p1, p_ps, p_scale, p_c3, p_a9, p_amp, p_dip_amp16, p_dip_image, $
    p_shift, p_thickness, p_lrad, p_l4r, p_lm4r, p_l8r, p_lamp, p_dr, p_dr2, p_tsh_amp0, p_tsh_amp1, $
    p_tail_strength, p_src_shape, p_src_scale, p_prc_shape, p_prc_scale, p_prc_w0, p_prc_w1, $
    p_r1_p, p_hh, p_h2, p_h4, p_h3, p_2h, p_sps, p_cps, p_b0, p_b1, p_b2, p_b3, p_b4, p_b5, p_b6, $
    p_b7, p_b8, p_r1f_reg, p_r1f_anti, p_ga_ky, p_ga_kz, p_ga_kx, p_ga_w, p_gb_ky, p_gb_kz, $
    p_gb_kx, p_gb_w
  ; The 23 model parameters: quadratic functions of the coupling index.
  a = reform([1d0, index, index^2] # fit)
  ps2 = ps^2
  amp_tail = a[0] + ps2 * a[1]
  amp_src = a[2] + ps2 * a[3]
  amp_prc = a[4] + ps2 * a[5]
  amp_r1 = a[6] + ps2 * a[7]
  a8 = a[8]
  p_a9 = a[9]
  tail_power = a[10]
  pressure_power = a[11]
  shift = a[12]
  tail_radius = a[13]
  hinge = a[14]
  src_scale = a[15]
  src_shape = a[16]
  prc_scale = a[17]
  prc_shape = a[18]
  prc_phase = a[19]
  colat = a[20]
  spread = a[21]
  thickness = a[22]
  ; Pressure scaling of the magnetospheric size (Lin et al., 2010 exponent).
  scale = (pdyn/2.01d0)^0.194d0

  ; --- Dipole shielding amplitudes ---
  c = tb.dip_coef
  imf5 = imf/5d0
  low2 = abs(imf5)/sqrt(1d0 + c[212]*imf5^2)
  high2 = abs(imf5)/sqrt(1d0 + c[213]*imf5^2)
  low = [1d0, imf5, low2, ps2*1d0, ps2*imf5, ps2*low2]
  high = [1d0, imf5, high2, ps2*1d0, ps2*imf5, ps2*high2]
  amp = reform(low # reform(c[0:101], 6, 17))
  dip_w1 = -amp[0:15]
  p_dip_amp16 = amp[16]
  amp = ps * reform(high # reform(c[102:203], 6, 17))
  dip_w2 = -amp[0:15]
  ; Parallel image dipole: driven by LOW (FACT1), as in DIPOLE_SHIELD.
  p_dip_image = ps * total(low*c[198:203], /double)

  ; --- Tail: loop radii and power-law amplitudes, shield fit ---
  kk = 0.5d0*dindgen(300)
  p_lrad = tail_radius + shift + kk
  p_lamp = -400d0 * (tail_radius/(p_lrad-shift))^tail_power
  p_l4r = 4d0*p_lrad
  p_lm4r = -4d0*p_lrad
  p_l8r = 8d0*p_lrad
  t = tb.tail_shield
  b = imf/10d0
  e = tail_power/0.6d0
  s = (shift-1.5d0)/3.5d0
  r = (tail_radius-7d0)/3d0
  mag = abs(b)
  drivers = [1d0, b, s, e, mag, s^2, e^2, b*s, s*e, b*e, b*mag, s^3, e^3, $
    b*s*e, mag*s, b*s^2, s^2*e, s*e^2, b*e^2, mag*e, r]
  tsh_w = reform(drivers # reform(t[0:503],21,24))
  nonlinear = t[510:528]
  norm = [1d0, b, mag, r, s, e]
  tsh_ky = total(norm*nonlinear[[0,5,6,12,13,14]], /double) * (1L+lindgen(24)/6L)
  tsh_kz = total(norm*nonlinear[[1,7,8,15,16,17]], /double) * (1L+lindgen(24) mod 6L)
  tsh_rdisk = 11d0*total([1d0, b, mag, r]*nonlinear[[9,3,4,18]], /double)
  amp = reform([1d0, b, mag] # reform(t[504:509],3,2))
  p_tsh_amp0 = amp[0]
  p_tsh_amp1 = amp[1]
  p_tail_strength = (pdyn / 2d0)^pressure_power
  ; Radius of the distant image disks (spd_geopack_ta15_disk_thin).
  p_dr = 1.41421356d0*tsh_rdisk
  p_dr2 = p_dr^2

  ; --- Symmetric ring current shield ---
  t = tb.src_shield
  s = (src_scale-1.5d0) / 0.5d0
  e = (src_shape-0.65d0) / 0.15d0
  drivers = [1d0, b, s, e, mag, s^2, e^2, b*s, s*e, b*e, b*mag, s^3, e^3, $
    b*s*e, mag*s, b*s^2, s^2*e, s*e^2, b*e^2, mag*e]
  src_w = reform(drivers # reform(t[0:399], 20, 20))
  wave = reform(reform(t[400:409], 2, 5) # [1d0, b, mag, s, e])
  src_ky = wave[0]*(1L + lindgen(20)/5L)
  src_kz = wave[1]*(1L + lindgen(20) mod 5L)

  ; --- Partial ring current shields ---
  s = (prc_scale-1.05d0) / 0.35d0
  e = (prc_shape-0.4d0) / 0.2d0
  t = tb.prc_shield_nm
  magq = abs(b) / sqrt(1d0 + t[242]*b^2)
  drivers = [1d0, b, magq, e, s, s^2, s^3, b*s, magq*s, b*s^2]
  nm_w = reform(drivers # reform(t[0:239], 10, 24))
  nm_ky = (t[240]+t[243]*s)*(1L + lindgen(24)/4L)
  nm_kz = (t[241]+t[244]*s)*(1L + lindgen(24) mod 4L)
  t = tb.prc_shield_dd
  magq = abs(b) / sqrt(1d0 + t[242]*b^2)
  drivers = [1d0, b, magq, e, s, s^2, s^3, b*s, magq*s, b*s^2]
  dd_w = reform(drivers # reform(t[0:239], 10, 24))
  dd_ky = (t[240]+t[243]*s)*(1L + lindgen(24)/4L)
  dd_kz = (t[241]+t[244]*s)*(1L + lindgen(24) mod 4L)
  t = tb.prcs_shield
  s = (prc_scale-1d0) / 0.5d0
  e = prc_shape
  drivers = [1d0, b, s, e, mag, s^2, e^2, b*s, s*e, b*e, b*mag, s^3, e^3, $
    b*s*e, mag*s, b*s^2, s^2*e, s*e^2, b*e^2, mag*e]
  prcs_w = reform(drivers # reform(t[0:399], 20, 20))
  wave = reform(reform(t[400:409], 2, 5) # [1d0, b, mag, s, e])
  prcs_ky = wave[0]*(1L + lindgen(20)/5L)
  prcs_kz = wave[1]*(1L + lindgen(20) mod 5L)

  ; --- Region 1 shields: regular and tilt-antisymmetric tables ---
  p = ps / 0.6d0
  b7 = imf / 7d0
  t = (colat-0.215d0) / 0.085d0
  s = (spread-0.18d0) / 0.07d0
  p2 = p^2
  terms = [1d0, b7, t, s, abs(b7), t^2, s^2, b7*t, t*s, b7*s]
  drivers = [terms, terms * p2]
  wavev = [1d0, b7, abs(b7), t, s]
  iy = 1L + lindgen(15)/5L
  iz = 1L + lindgen(15) mod 5L
  table = tb.r1_regular
  weights = reform(drivers # reform(table[0:599], 20, 30))
  wave = reform(wavev # reform(table[600:619], 5, 4))
  roky = wave[0]*iy
  rokz = wave[1]*iz
  reky = wave[2]*iy
  rekz = wave[3]*iz
  row = weights[0:14]
  rew = weights[15:29]
  table = tb.r1_antisymmetric
  weights = reform(drivers # reform(table[0:599], 20, 30))
  wave = reform(wavev # reform(table[600:619], 5, 4))
  aoky = wave[0]*iy
  aokz = wave[1]*iz
  aeky = wave[2]*iy
  aekz = wave[3]*iz
  aow = weights[0:14]
  aew = weights[15:29]

  ; --- Warping coefficients and powers of the hinging distance ---
  wf = tb.warp_fit
  warp = wf[0:8] + (imf/5d0)*wf[9:17] + (hinge/8d0-1d0)*wf[18:26]
  p_b0 = warp[0] & p_b1 = warp[1] & p_b2 = warp[2] & p_b3 = warp[3] & p_b4 = warp[4]
  p_b5 = warp[5] & p_b6 = warp[6] & p_b7 = warp[7] & p_b8 = warp[8]
  p_hh = hinge
  p_h2 = hinge^2
  p_h4 = hinge^4
  p_h3 = hinge^3
  p_2h = 2d0*hinge
  p_sps = sin(ps)
  p_cps = cos(ps)

  ; --- Harmonic groups (spd_geopack_ta15_concat): group A (16 terms per
  ; expansion) dipole perpendicular and parallel, Region 1 regular odd and
  ; even, antisymmetric odd and even; group B (24 terms) tail, SRC, PRC
  ; noon-midnight, dawn-dusk and axisymmetric. Unused terms stay zero.
  p_ga_ky = dblarr(96)
  p_ga_ky[0] = k_dpky & p_ga_ky[16] = k_dqky & p_ga_ky[32] = roky
  p_ga_ky[48] = reky & p_ga_ky[64] = aoky & p_ga_ky[80] = aeky
  p_ga_kz = dblarr(96)
  p_ga_kz[0] = k_dpkz & p_ga_kz[16] = k_dqkz & p_ga_kz[32] = rokz
  p_ga_kz[48] = rekz & p_ga_kz[64] = aokz & p_ga_kz[80] = aekz
  p_ga_kx = dblarr(96)
  p_ga_kx[0] = k_dpkx & p_ga_kx[16] = k_dqkx & p_ga_kx[32] = sqrt(roky^2 + rokz^2)
  p_ga_kx[48] = sqrt(reky^2 + rekz^2) & p_ga_kx[64] = sqrt(aoky^2 + aokz^2)
  p_ga_kx[80] = sqrt(aeky^2 + aekz^2)
  p_ga_w = dblarr(96)
  p_ga_w[0] = dip_w1 & p_ga_w[16] = dip_w2 & p_ga_w[32] = row
  p_ga_w[48] = rew & p_ga_w[64] = aow & p_ga_w[80] = aew
  p_gb_ky = dblarr(120)
  p_gb_ky[0] = tsh_ky & p_gb_ky[24] = src_ky & p_gb_ky[48] = nm_ky
  p_gb_ky[72] = dd_ky & p_gb_ky[96] = prcs_ky
  p_gb_kz = dblarr(120)
  p_gb_kz[0] = tsh_kz & p_gb_kz[24] = src_kz & p_gb_kz[48] = nm_kz
  p_gb_kz[72] = dd_kz & p_gb_kz[96] = prcs_kz
  p_gb_kx = dblarr(120)
  p_gb_kx[0] = sqrt(tsh_ky^2 + tsh_kz^2) & p_gb_kx[24] = sqrt(src_ky^2 + src_kz^2)
  p_gb_kx[48] = sqrt(nm_ky^2 + nm_kz^2) & p_gb_kx[72] = sqrt(dd_ky^2 + dd_kz^2)
  p_gb_kx[96] = sqrt(prcs_ky^2 + prcs_kz^2)
  p_gb_w = dblarr(120)
  p_gb_w[0] = tsh_w & p_gb_w[24] = src_w & p_gb_w[48] = nm_w
  p_gb_w[72] = dd_w & p_gb_w[96] = prcs_w

  ; --- Scalars used by the evaluation ---
  p_ps = ps
  p_scale = scale
  p_c3 = scale^3
  p_amp = [amp_tail, amp_src, amp_prc]
  p_shift = shift
  p_thickness = thickness
  p_src_shape = src_shape
  p_src_scale = src_scale
  p_prc_shape = prc_shape
  p_prc_scale = prc_scale
  p_prc_w0 = -cos(prc_phase)
  p_prc_w1 = sin(prc_phase)
  p_r1_p = p
  p_r1f_reg = scale * amp_r1
  p_r1f_anti = scale * (ps * a8)
  spd_geopack_ta15_wires1, colat, spread, ps
end

;+
; Procedure:
;     spd_geopack_ta15_loop1
;
; Purpose:
;     One softened current loop (spd_geopack_ta15_loop) at one point, with
;     zero radial slope of the half-width (ring currents). Scalar
;     arguments; polynomial coefficients from spd_geopack_ta15_k1.
;-

pro spd_geopack_ta15_loop1, radius, thickness, x, y, z, bx, by, bz
  compile_opt idl2
  common spd_geopack_ta15_k1, k_dip_ax, k_dip_az, k_dip_shift, k_la0, k_la1, k_la2, k_la3, k_la4, $
    k_lb0, k_lb1, k_lb2, k_lb3, k_lb4, k_da0, k_da1, k_da2, k_da3, k_db0, k_db1, k_db2, k_db3, $
    k_disk_x4, k_disk_z4, k_sfit, k_pfit, k_smode0, k_smode1, k_pmode0, k_pmode1, $
    k_di_i0, k_di_i1, k_di_i2, k_di_i3, k_di_dir, k_di_a1, k_di_b2, k_di_b1, k_di_a2, $
    k_ga_gi, k_gb_gi, k_dpky, k_dpkz, k_dpkx, k_dqky, k_dqkz, k_dqkx
  rho = sqrt(x^2 + y^2)
  if rho le 1d-8 then begin
    bx = 0d0 * radius
    by = bx
    bz = (!dpi/4d0) * radius / (radius^2 + z^2 + thickness^2)^1.5d0
    return
  endif
  ; Match the small-radius extension used when fitting the amplitudes.
  r = rho > 1d-3
  q = (radius + r)^2 + z^2 + thickness^2
  p = 1d0 - 4d0*radius*r/q
  poly_b = (((k_lb4*p + k_lb3)*p + k_lb2)*p + k_lb1)*p + k_lb0
  logp = alog(p)
  f = ((((k_la4*p + k_la3)*p + k_la2)*p + k_la1)*p + k_la0) - logp*poly_b
  deriv = (((k_da3*p + k_da2)*p + k_da1)*p + k_da0) - poly_b/p - $
    logp*(((k_db3*p + k_db2)*p + k_db1)*p + k_db0)
  radial_scale = radius + r + thickness*0d0
  dpr = (-4d0*radius/q) * (1d0 - 2d0*r*radial_scale/q)
  br = z * (f - 8d0*radius*r*deriv/q) / q^1.5d0
  bx = br * (x/r)
  by = br * (y/r)
  bz = (f/r + deriv*dpr - f*radial_scale/q) / sqrt(q)
end

;+
; Procedure:
;     spd_geopack_ta15_axis1
;
; Purpose:
;     Axisymmetric ring current (spd_geopack_ta15_axisymmetric) at one
;     point (scalars x, y, z): FIT, MODE0, MODE1 from the table (SRC or
;     PRCS).
;-

pro spd_geopack_ta15_axis1, fit, mode0, mode1, x, y, z, bx, by, bz
  compile_opt idl2
  rho = sqrt(x^2 + y^2) > 1d-9
  f2 = fit[2]
  f7 = fit[7]
  delta0 = (rho-fit[3]) / f2
  delta1 = z / f2
  phase0 = delta0 * f7
  phase1 = delta1 * f7
  envelope = exp(-(delta0^2 + delta1^2))
  s0 = sin(phase0)
  c0 = cos(phase0)
  c1 = cos(phase1)
  s1 = sin(phase1)
  s20 = sin(2d0*phase0)
  c20 = cos(2d0*phase0)
  c21 = cos(2d0*phase1)
  s21 = sin(2d0*phase1)
  ; Columns: map shift, its radial gradient, its vertical gradient.
  harmonics = [[1d0, s0, c0, c1, s20, c20, c21], $
    [0d0, c0, -s0, 0d0, 2d0*c20, -2d0*s20, 0d0], $
    [0d0, 0d0, 0d0, -s1, 0d0, 0d0, -2d0*s21]]
  m0 = mode0 # harmonics
  m1 = mode1 # harmonics
  adjustment0 = envelope * m0[0]
  adjustment1 = envelope * m1[0]
  scale0 = 1d0 + adjustment0
  scale1 = 1d0 + adjustment1
  ef = envelope*f7
  jr0 = rho * (ef*m0[1] - 2d0*delta0*adjustment0) / f2
  jr1 = z * (ef*m1[1] - 2d0*delta0*adjustment1) / f2
  jz0 = rho * (ef*m0[2] - 2d0*delta1*adjustment0) / f2
  jz1 = z * (ef*m1[2] - 2d0*delta1*adjustment1) / f2
  jr0 += scale0
  jz1 += scale1
  spd_geopack_ta15_loop1, fit[3], fit[4], scale0*x, scale0*y, scale1*z, ux, uy, uz
  ux *= 34d0
  uy *= 34d0
  uz *= 34d0
  spd_geopack_ta15_loop1, fit[5], fit[6], x, y, z, sx, sy, sz
  sx *= 34d0
  sy *= 34d0
  sz *= 34d0
  br = (x*ux + y*uy)/rho
  radial_field = scale0*(jz1*br - jz0*uz)
  wx = radial_field*x/rho
  wy = radial_field*y/rho
  wz = scale0*(jr0*uz - jr1*br)
  bx = fit[0]*wx + fit[1]*sx
  by = fit[0]*wy + fit[1]*sy
  bz = fit[0]*wz + fit[1]*sz
end

;+
; Procedure:
;     spd_geopack_ta15_ring1
;
; Purpose:
;     Dayside compression map of a ring current (spd_geopack_ta15_ring_map)
;     at one point: the mapped point (sx, sy, sz) and the factors of the
;     pull-back (spd_geopack_ta15_pull1), as scalars.
;-

pro spd_geopack_ta15_ring1, eps, scale, x, y, z, sx, sy, sz, cp, sp, cost, sint, st, ct, $
  g4, g7, g8, g9, g10, g11, g12
  compile_opt idl2
  pos0 = scale * x
  pos1 = scale * y
  pos2 = scale * z
  cyl = sqrt(pos1^2 + pos2^2)
  r = sqrt(pos0^2 + cyl^2)
  theta = atan(cyl, pos0)
  st = sin(theta)
  ct = cos(theta)
  bend = 0.07d0 * r^eps
  t = theta - bend*st
  radial = 1d0 - 0.17d0 * sin(theta/2d0)^2
  dtt = 1d0 - bend*ct
  r_dtr = -eps * bend * st
  drt_over_r = -0.085d0*st
  sint = sin(t)
  cost = cos(t)
  if cyl gt 1d-5 then begin
    cp = pos1/cyl
    sp = pos2/cyl
    azimuth = sint/st
  endif else begin
    cp = 1d0
    sp = 0d0
    azimuth = dtt
  endelse
  radius = radial*r
  sx = radius*cost
  sy = radius*sint*cp
  sz = radius*sint*sp
  rdtt = radial*dtt
  g4 = abs(sint)
  g7 = azimuth*radial
  g8 = azimuth*radial^2
  g9 = rdtt
  g10 = drt_over_r
  g11 = r_dtr
  g12 = radial*(rdtt - drt_over_r*r_dtr)
end

;+
; Procedure:
;     spd_geopack_ta15_pull1
;
; Purpose:
;     Pull back ring current fields through the compression map
;     (spd_geopack_ta15_ring_pull) with the scalar factors of
;     spd_geopack_ta15_ring1; FX, FY, FZ are scalars or vectors (several
;     modes at the same point).
;-

pro spd_geopack_ta15_pull1, cp, sp, cost, sint, st, ct, g4, g7, g8, g9, g10, g11, g12, $
  fx, fy, fz, bx, by, bz
  compile_opt idl2
  meridian = fy*cp + fz*sp
  fr = cost*fx + sint*meridian
  ft = cost*meridian - g4*fx
  fp = cp*fz - sp*fy
  br = g7*(g9*fr - g10*ft)
  bt = g8*(ft - g11*fr)
  bp = g12*fp
  meridian = st*br + ct*bt
  bx = ct*br - st*bt
  by = cp*meridian - sp*bp
  bz = sp*meridian + cp*bp
end

;+
; Procedure:
;     spd_geopack_ta15_quad2
;
; Purpose:
;     Meridional profiles of the partial ring current at one point
;     (spd_geopack_ta15_quad_mode): the radial profile (ABR fit) with its
;     derivative along r, and the polar profile (ABT fit) with its
;     derivative along theta, computed together on 12-vectors (6 terms of
;     the radial fit, then 6 of the polar fit; constants in the common
;     block spd_geopack_ta15_kq, see spd_geopack_ta15_point_init).
;     Element by element these are the operations of
;     spd_geopack_ta15_quad_mode, so the results have the same bits: the
;     terms peak^a are formed as (peak^a) * f with f = 1 or alpha^a37 or
;     (1-alpha)^a37 (term 0 is 1^0 * 1 = 1), the slopes as a*dlog plus the
;     alpha terms, and each sum over 6 terms with TOTAL along the first
;     dimension of a [6, 2] array (sequential, as TOTAL of a 6-vector).
;
; Inputs:
;     r, s, c: radius, sin and cos of the colatitude. s2, alpha: s^2 >
;     1d-10 and the clipped s2/r.
;
; Outputs:
;     value: [radial, polar] profiles. derivative: [d(radial)/dr,
;     d(polar)/dtheta].
;-

pro spd_geopack_ta15_quad2, r, s, c, s2, alpha, value, derivative
  compile_opt idl2
  common spd_geopack_ta15_kq, q_center6, q_a18, q_a19, q_a20, q_a37, q_expo12, q_idx12, $
    q_w6idx, q_powers4, q_l0idx, q_l1idx, q_amp0, q_amp1, q_amp2, q_rpow, q_rscale, q_zscale, $
    q_zpow, q_rpow_r, q_zpow_r, q_powers_t, q_amp0_t, q_amp1_t, q_amp2_t, q_zpow_t
  width_var = q_a19*(r/10d0)^q_a20
  width = q_a18+width_var
  w6 = width[q_w6idx]
  plus = sqrt((alpha+q_center6)^2 + w6^2)
  minus = sqrt((alpha-q_center6)^2 + w6^2)
  peak = 2d0/(plus+minus)
  factor = replicate(1d0, 12)
  factor[[2, 8]] = alpha^q_a37
  factor[[5, 11]] = (1d0-alpha)^q_a37
  terms = ([1d0, peak])[q_idx12]^q_expo12 * factor
  lat = s2^q_powers4
  numer = (q_amp0 + lat[q_l0idx]*q_amp1) + lat[q_l1idx]*q_amp2
  radial_factor = (r/q_rscale)^q_rpow
  z_scale = (r/q_zscale)^2
  z_base = z_scale*c^2
  vertical = z_base^q_zpow
  denom = 1d0 + radial_factor + vertical
  weights = terms / denom
  value = total(reform(numer*weights, 6, 2), 1, /double)
  ; Radial fit: derivative along r; polar fit: along theta.
  da = [-alpha/r, 2d0*s*c/r]
  dw = [q_a20[0]*width_var[0]/r, 0d0]
  dlat = 2d0*s*c*q_powers_t*s2^(q_powers_t-1d0)
  dnum = [replicate(0d0, 6), (0d0*q_amp0_t + dlat[0]*q_amp1_t) + dlat[1]*q_amp2_t]
  dden = [(q_rpow_r*radial_factor[0:5] + 2d0*q_zpow_r*vertical[0:5])/r, $
    -2d0*s*c*z_scale[6:11]*q_zpow_t*z_base[6:11]^(q_zpow_t-1d0)]
  da6 = da[q_w6idx]
  wdw6 = (width*dw)[q_w6idx]
  dlog = -(((alpha+q_center6)*da6+wdw6)/plus + ((alpha-q_center6)*da6+wdw6)/minus)/(plus+minus)
  slope = q_expo12 * ([0d0, dlog])[q_idx12]
  a37da = q_a37*da
  slope[[2, 8]] = slope[[2, 8]] + a37da/alpha
  slope[[5, 11]] = slope[[5, 11]] - a37da/(1d0-alpha)
  derivative = total(reform(weights*(dnum + numer*(slope - dden/denom)), 6, 2), 1, /double)
end

;+
; Procedure:
;     spd_geopack_ta15_prc_modes1
;
; Purpose:
;     The one-point branch of spd_geopack_ta15_prc_modes: noon-midnight
;     (nx, ny, nz) and dawn-dusk (dx, dy, dz) partial ring current modes at
;     a scalar point.
;-

pro spd_geopack_ta15_prc_modes1, x, y, z, nx, ny, nz, dx, dy, dz
  compile_opt idl2
  ; spd_geopack_sphcar, /to_sphere (shared radius and colatitude).
  equatorial = sqrt((x*x) + (y*y))
  r = sqrt((equatorial*equatorial) + (z*z))
  theta = atan(equatorial, z)
  lon_nm = atan(y, x)
  lon_dd = atan(x, -y)
  ; GEOPACK uses the zero meridian on the polar axis.
  if equatorial eq 0d0 then begin
    lon_nm = 0d0
    lon_dd = 0d0
  endif
  phi_nm = (lon_nm + (lon_nm lt 0d0)*(2d0*!dpi))
  phi_dd = (lon_dd + (lon_dd lt 0d0)*(2d0*!dpi))
  ; A tiny negative longitude rounds to exactly 2 pi when shifted; that
  ; direction is longitude 0.
  if phi_nm ge 2d0*!dpi then phi_nm = 0d0
  if phi_dd ge 2d0*!dpi then phi_dd = 0d0
  ; Meridional profiles.
  s = sin(theta)
  c = cos(theta)
  s2 = s^2 > 1d-10
  alpha = s2/r
  if alpha ge 1d0 then alpha = 0.9999d0
  spd_geopack_ta15_quad2, r, s, c, s2, alpha, value, derivative
  radial = value[0]
  polar = value[1]
  dr = derivative[0]
  dt = derivative[1]
  bp_factor = s^2*c*(2d0*radial+r*dr) + s*dt + c*polar
  ; Noon-midnight mode, then spd_geopack_bspcar.
  cp = cos(phi_nm)
  sp = sin(phi_nm)
  br = cp*s*c*radial
  bt = cp*polar
  bp = -sp * bp_factor
  horizontal = br*s + bt*c
  nx = horizontal*cp - bp*sp
  ny = horizontal*sp + bp*cp
  nz = br*c - bt*s
  ; Dawn-dusk mode: same profiles at longitude phi_dd, rotated back.
  cp = cos(phi_dd)
  sp = sin(phi_dd)
  br = cp*s*c*radial
  bt = cp*polar
  bp = -sp * bp_factor
  horizontal = br*s + bt*c
  fx = horizontal*cp - bp*sp
  fy = horizontal*sp + bp*cp
  dz = br*c - bt*s
  dx = fy
  dy = -fx
end

;+
; Procedure:
;     spd_geopack_ta15_eval1
;
; Purpose:
;     External TA15 field at one point for the parameter row whose setup is
;     in the common block spd_geopack_ta15_p1 (see spd_geopack_ta15_cache).
;     The same operations as spd_geopack_ta15_eval (hence the same bits):
;     harmonic expansions of group A, dipole shield and penetrated IMF,
;     tilt deformation map, harmonic expansions of group B, tail, SRC, PRC,
;     tilt of the three sources, Region 1 currents.
;
; Inputs:
;     by, imf: IMF By and Bz. x, y, z: GSM position (Earth radii), scalars.
;
; Outputs:
;     bx, by_out, bz: External field (nT).
;-

pro spd_geopack_ta15_eval1, by, imf, x, y, z, bx, by_out, bz
  compile_opt idl2
  common spd_geopack_ta15_k1, k_dip_ax, k_dip_az, k_dip_shift, k_la0, k_la1, k_la2, k_la3, k_la4, $
    k_lb0, k_lb1, k_lb2, k_lb3, k_lb4, k_da0, k_da1, k_da2, k_da3, k_db0, k_db1, k_db2, k_db3, $
    k_disk_x4, k_disk_z4, k_sfit, k_pfit, k_smode0, k_smode1, k_pmode0, k_pmode1, $
    k_di_i0, k_di_i1, k_di_i2, k_di_i3, k_di_dir, k_di_a1, k_di_b2, k_di_b1, k_di_a2, $
    k_ga_gi, k_gb_gi, k_dpky, k_dpkz, k_dpkx, k_dqky, k_dqkz, k_dqkx
  common spd_geopack_ta15_p1, p_ps, p_scale, p_c3, p_a9, p_amp, p_dip_amp16, p_dip_image, $
    p_shift, p_thickness, p_lrad, p_l4r, p_lm4r, p_l8r, p_lamp, p_dr, p_dr2, p_tsh_amp0, p_tsh_amp1, $
    p_tail_strength, p_src_shape, p_src_scale, p_prc_shape, p_prc_scale, p_prc_w0, p_prc_w1, $
    p_r1_p, p_hh, p_h2, p_h4, p_h3, p_2h, p_sps, p_cps, p_b0, p_b1, p_b2, p_b3, p_b4, p_b5, p_b6, $
    p_b7, p_b8, p_r1f_reg, p_r1f_anti, p_ga_ky, p_ga_kz, p_ga_kx, p_ga_w, p_gb_ky, p_gb_kz, $
    p_gb_kx, p_gb_w
  common spd_geopack_ta15_point_wires, wx, wy, wz, wdx, wdy, wdz, w00, w11, w01, weight, w0
  rx = x * p_scale
  ry = y * p_scale
  rz = z * p_scale

  ; --- Group A harmonics at the compressed point (spd_geopack_ta15_harm_group;
  ; cosine in Y, sine or cosine in Z): dipole shield perpendicular (0) and
  ; parallel (1), Region 1 regular odd/even (2, 3), antisymmetric odd/even
  ; (4, 5).
  kyy = p_ga_ky*ry
  kzz = p_ga_kz*rz
  py = cos(kyy)
  dy = -p_ga_ky*sin(kyy)
  sz = sin(kzz)
  cz = cos(kzz)
  pz = ([sz, cz])[k_ga_gi]
  dz = ([p_ga_kz*cz, -p_ga_kz*sz])[k_ga_gi]
  amplitude = p_ga_w * exp(rx*p_ga_kx)
  hx = total(reform(amplitude*p_ga_kx*py*pz, 16, 6), 1, /double)
  hy = total(reform(amplitude*dy*pz, 16, 6), 1, /double)
  hz = total(reform(amplitude*py*dz, 16, 6), 1, /double)

  ; --- Dipole shield (spd_geopack_ta15_dipole_shield): both image dipoles
  ; (spd_geopack_ta15_dipole) as 2-vectors ---
  dpx = rx - k_dip_shift
  r2 = 0d0 + dpx^2 + ry^2 + rz^2
  t3 = 3d0 * (0d0 + k_dip_ax*dpx + 0d0*ry + k_dip_az*rz)
  f = 30574d0 / r2^1.5d0
  dx = f * (k_dip_ax - t3*dpx/r2)
  dy = f * (0d0 - t3*ry/r2)
  dz = f * (k_dip_az - t3*rz/r2)
  fx = hx[0] + p_dip_amp16*dx[0]
  fy = hy[0] + p_dip_amp16*dy[0]
  fz = hz[0] + p_dip_amp16*dz[0]
  fx = fx + hx[1]
  fy = fy + hy[1]
  fz = fz + hz[1]
  ; Shield plus the penetrated IMF (x component a9 * 0).
  fx = p_c3 * (fx + p_dip_image*dx[1]) + p_a9 * 0d0
  fy = p_c3 * (fy + p_dip_image*dy[1]) + p_a9 * by
  fz = p_c3 * (fz + p_dip_image*dz[1]) + p_a9 * imf

  ; --- Tilt deformation map (spd_geopack_ta15_deform_map, one point):
  ; the map at a 13-point stencil, its Jacobian and cofactors ---
  warped = p_ps ne 0d0
  if warped then begin
    transverse = sqrt(rx^2 + rz^2)
    step_xz = 1d-4 * (transverse > 0.01d0)
    step_y = 1d-4 * (abs(ry) > 1d0)
    delta = [-2d0,-1d0,1d0,2d0]
    px = replicate(rx, 13)
    qy = replicate(ry, 13)
    qz = replicate(rz, 13)
    px[1:4] += step_xz*delta
    qy[5:8] += step_y*delta
    qz[9:12] += step_xz*delta
    rho2 = px^2 + qz^2
    rho = sqrt(rho2)
    safe = rho + (rho eq 0d0)
    c = px/safe
    s_ = qz/safe
    root = sqrt(sqrt(rho2^2+p_h4))
    divisor = (root+p_hh)*(root^2+p_h2)
    height = p_ps*rho2^2/divisor + p_sps*px + p_cps*qz
    envelope = height^2/(p_h2+height^2)
    angular = 1d0 - envelope*(p_b0+c*p_b1+(2d0*c^2-1d0)*p_b2)
    angle = p_ps * angular * (1d0 + px*rho2/divisor)
    st = p_ps*s_
    s_2 = s_^2
    stretch = 1d0 + (rho/p_h2)*st*(p_b3+p_b4*s_2+p_b5*st) + $
      (rho2/p_h3)*st*(p_b6+p_b7*s_2+p_b8*st)
    ca = cos(angle)
    sa = sin(angle)
    u = stretch*(ca*px - sa*qz)
    v = stretch*(sa*px + ca*qz)
    ; The second deformation rotates about X, retaining the radius in Y-Z.
    rho2 = qy^2 + v^2
    root = sqrt(sqrt(rho2^2+p_h4))
    twist = p_ps*exp(u/p_2h)*qy*rho2/((root+p_hh)*(root^2+p_h2))
    ct = cos(twist)
    stw = sin(twist)
    cy = ct*qy - stw*v
    cz = stw*qy + ct*v
    coords = [u, cy, cz]
    mx = u[0]
    my = cy[0]
    mz = cz[0]
    jac = (8d0*(coords[k_di_i2]-coords[k_di_i1]) - (coords[k_di_i3]-coords[k_di_i0]))/12d0
    jac = jac / ([step_xz, step_y, step_xz])[k_di_dir]
    area = jac[k_di_a1]*jac[k_di_b2] - jac[k_di_b1]*jac[k_di_a2]
  endif else begin
    mx = rx & my = ry & mz = rz
  endelse

  ; --- Group B harmonics at the warped point (sine in Z, cosine or sine
  ; in Y): tail (0), SRC (1), PRC noon-midnight (2), dawn-dusk (3),
  ; axisymmetric (4) ---
  kyy = p_gb_ky*my
  kzz = p_gb_kz*mz
  sy = sin(kyy)
  cy = cos(kyy)
  py = ([cy, sy])[k_gb_gi]
  dy = ([-p_gb_ky*sy, p_gb_ky*cy])[k_gb_gi]
  pz = sin(kzz)
  dz = p_gb_kz*cos(kzz)
  amplitude = p_gb_w * exp(mx*p_gb_kx)
  gx = total(reform(amplitude*p_gb_kx*py*pz, 24, 5), 1, /double)
  gy = total(reform(amplitude*dy*pz, 24, 5), 1, /double)
  gz = total(reform(amplitude*py*dz, 24, 5), 1, /double)

  ; --- Tail (spd_geopack_ta15_tail): 300 loops, then the shield ---
  dtx = mx - p_shift
  rho = sqrt(dtx^2 + my^2)
  width = p_thickness + 3.5d0 * (rho+dtx)*rho/(rho^2+25d0)
  slope = 175d0 * (rho+dtx)/(rho^2+25d0)^2
  rr = rho > 1d-3
  xr = dtx/rr
  yr = my/rr
  if rho le 1d-8 then begin
    lx = 0d0 * p_lrad
    ly = lx
    lz = (!dpi/4d0) * p_lrad / (p_lrad^2 + mz^2 + width^2)^1.5d0
  endif else begin
    rsum = p_lrad + rr
    q = rsum*rsum + mz^2 + width^2
    p = 1d0 - p_l4r*rr/q
    poly_b = (((k_lb4*p + k_lb3)*p + k_lb2)*p + k_lb1)*p + k_lb0
    logp = alog(p)
    f = ((((k_la4*p + k_la3)*p + k_la2)*p + k_la1)*p + k_la0) - logp*poly_b
    deriv = (((k_da3*p + k_da2)*p + k_da1)*p + k_da0) - poly_b/p - $
      logp*(((k_db3*p + k_db2)*p + k_db1)*p + k_db0)
    radial_scale = rsum + width*slope
    dpr = (p_lm4r/q) * (1d0 - 2d0*rr*radial_scale/q)
    br = mz * (f - p_l8r*rr*deriv/q) / q^1.5d0
    lx = br * xr
    ly = br * yr
    lz = (f/rr + deriv*dpr - f*radial_scale/q) / sqrt(q)
  endelse
  ux = total(p_lamp*lx, /double)
  uy = total(p_lamp*ly, /double)
  uz = total(p_lamp*lz, /double)
  ; Shield: harmonics plus two pairs of thin-disk images at Z = -+50 and
  ; -+70 (spd_geopack_ta15_disk_thin on 4-vectors [50-, 50+, 70-, 70+]).
  ddx = mx - k_disk_x4
  xy2 = ddx^2+my^2
  zd = mz + k_disk_z4
  height = abs(zd) + p_dr
  d = sqrt(xy2+height^2)
  dweight = p_dr2 / d^3
  parity = 1d0 - 2d0*(zd lt 0d0)
  nx = -parity*dweight*ddx
  ny = -parity*dweight*my
  nz = -dweight*height
  sx = gx[0] + p_tsh_amp0*(nx[0]+nx[1])
  sy = gy[0] + p_tsh_amp0*(ny[0]+ny[1])
  sz = gz[0] + p_tsh_amp0*(nz[0]+nz[1])
  sx = sx + p_tsh_amp1*(nx[2]+nx[3])
  sy = sy + p_tsh_amp1*(ny[2]+ny[3])
  sz = sz + p_tsh_amp1*(nz[2]+nz[3])
  tx = (ux + sx)*p_tail_strength
  ty = (uy + sy)*p_tail_strength
  tz = (uz + sz)*p_tail_strength

  ; --- SRC (spd_geopack_ta15_src): compression map, axisymmetric field,
  ; pull-back, plus its shield ---
  spd_geopack_ta15_ring1, p_src_shape, p_src_scale, mx, my, mz, qx, qy, qz, cp, sp, cost, sint, $
    st, ct, g4, g7, g8, g9, g10, g11, g12
  spd_geopack_ta15_axis1, k_sfit, k_smode0, k_smode1, qx, qy, qz, ex, ey, ez
  spd_geopack_ta15_pull1, cp, sp, cost, sint, st, ct, g4, g7, g8, g9, g10, g11, g12, $
    ex, ey, ez, ux, uy, uz
  srx = gx[1] + ux
  sry = gy[1] + uy
  srz = gz[1] + uz

  ; --- PRC (spd_geopack_ta15_prc): noon-midnight, dawn-dusk and
  ; axisymmetric modes, pulled back together (3-vectors) ---
  spd_geopack_ta15_ring1, p_prc_shape, p_prc_scale, mx, my, mz, qx, qy, qz, cp, sp, cost, sint, $
    st, ct, g4, g7, g8, g9, g10, g11, g12
  spd_geopack_ta15_prc_modes1, qx, qy, qz, nmx, nmy, nmz, ddx, ddy, ddz
  spd_geopack_ta15_axis1, k_pfit, k_pmode0, k_pmode1, qx, qy, qz, ex, ey, ez
  spd_geopack_ta15_pull1, cp, sp, cost, sint, st, ct, g4, g7, g8, g9, g10, g11, g12, $
    [nmx, ddx, ex], [nmy, ddy, ey], [nmz, ddz, ez], ux, uy, uz
  ; Noon-midnight (weight -cos(phase)), dawn-dusk (sin(phase)) and
  ; axisymmetric (1) modes, summed in that order.
  prx = 0d0 + p_prc_w0*(ux[0]+gx[2]) + p_prc_w1*(ux[1]+gx[3]) + 1d0*(ux[2]+gx[4])
  pry = 0d0 + p_prc_w0*(uy[0]+gy[2]) + p_prc_w1*(uy[1]+gy[3]) + 1d0*(uy[2]+gy[4])
  prz = 0d0 + p_prc_w0*(uz[0]+gz[2]) + p_prc_w1*(uz[1]+gz[3]) + 1d0*(uz[2]+gz[4])

  ; --- Tilt the three sources (spd_geopack_ta15_tilt_apply) and add them,
  ; weighted by their amplitudes, in the order tail, SRC, PRC ---
  ux = [tx, srx, prx]
  uy = [ty, sry, pry]
  uz = [tz, srz, prz]
  if warped then begin
    vx = ux*area[0] + uy*area[1] + uz*area[2]
    vy = ux*area[3] + uy*area[4] + uz*area[5]
    vz = ux*area[6] + uy*area[7] + uz*area[8]
  endif else begin
    vx = ux & vy = uy & vz = uz
  endelse
  vx = p_amp * vx
  vy = p_amp * vy
  vz = p_amp * vz
  fx = fx + vx[0] + vx[1] + vx[2]
  fy = fy + vy[0] + vy[1] + vy[2]
  fz = fz + vz[0] + vz[1] + vz[2]

  ; --- Region 1 currents (spd_geopack_ta15_fac_core at one point):
  ; Biot-Savart sums of the northern (segments 0-349) and southern
  ; (350-699) wires in the tilted wire frame ---
  px = rx*p_cps - rz*p_sps
  pz = rx*p_sps + rz*p_cps
  qx = px - wx
  qy = ry - wy
  qz = pz - wz
  ex = qx - wdx
  ey = qy - wdy
  ez = qz - wdz
  n0 = sqrt(qx*qx + qy*qy + qz*qz + w00)
  n1 = sqrt(ex*ex + ey*ey + ez*ez + w11)
  dot = qx*ex + qy*ey + qz*ez + w01
  product = n0*n1
  numerator = weight * (n0+n1)
  denominator = product*(product+dot)
  ; At the common origin each first segment is radial, so its Biot-Savart
  ; cross product vanishes everywhere along the segment.
  if rx eq 0d0 && ry eq 0d0 && rz eq 0d0 then begin
    first = where(w0 eq 0d0)
    numerator[first] = 0d0
    denominator[first] = 1d0
  endif
  factor = numerator / denominator
  hwx = total(reform(factor*(wdy*qz - wdz*qy), 350, 2, /overwrite), 1, /double)
  hwy = total(reform(factor*(wdz*qx - wdx*qz), 350, 2, /overwrite), 1, /double)
  hwz = total(reform(factor*(wdx*qy - wdy*qx), 350, 2, /overwrite), 1, /double)
  ; Back to GSM: [north, south] 2-vectors.
  nsx = hwx*p_cps + hwz*p_sps
  nsz = hwz*p_cps - hwx*p_sps
  ; The released fits use a rounded current normalization for the odd mode.
  k = 15.69563d0 * 63.712d0/1000d0
  p = p_r1_p
  ; Regular mode (odd + p*even shields), weight scale*w3.
  fx = fx + p_r1f_reg * ((nsx[0] + nsx[1]) + (hx[2] + p*hx[3]))
  fy = fy + p_r1f_reg * ((hwy[0] + hwy[1]) + (hy[2] + p*hy[3]))
  fz = fz + p_r1f_reg * ((nsz[0] + nsz[1]) + (hz[2] + p*hz[3]))
  ; Tilt-antisymmetric mode (p*odd + even shields), weight scale*ps*a8.
  bx = fx + p_r1f_anti * ((nsx[0] - nsx[1]) * k + (p*hx[4] + hx[5]))
  by_out = fy + p_r1f_anti * ((hwy[0] - hwy[1]) * k + (p*hy[4] + hy[5]))
  bz = fz + p_r1f_anti * ((nsz[0] - nsz[1]) * k + (p*hz[4] + hz[5]))
end

;+
; Procedure:
;     spd_geopack_ta15_cache
;
; Purpose:
;     Make sure the one-point setup in the common blocks
;     spd_geopack_ta15_p1 and spd_geopack_ta15_point_wires belongs to this
;     parameter row and tilt; rebuild it otherwise (spd_geopack_ta15_setup1).
;     The key holds the variant, PARMOD[0:3] and the tilt, so a setup is
;     never reused for another row. The key is cleared while the setup is
;     rebuilt, so an interrupted rebuild is never reused.
;-

pro spd_geopack_ta15_cache, isb, tb, p0, p1, p2, p3, ps
  compile_opt idl2
  common spd_geopack_ta15_point_key, last_key
  key = [double(isb), p0, p1, p2, p3, ps]
  if n_elements(last_key) ne 0 then if array_equal(key, last_key) then return
  last_key = !values.d_nan
  spd_geopack_ta15_point_init, tb
  fit = isb ? tb.fit_b : tb.fit_n
  spd_geopack_ta15_setup1, tb, fit, double(p0), double(p1), double(p2), double(p3), double(ps)
  last_key = key
end

;+
; Procedure:
;     spd_geopack_ta15_field
;
; Purpose:
;     External magnetic field of the TA15 model (Tsyganenko and Andreeva,
;     2015) at one or more GSM positions. TA15B and TA15N share all current
;     systems and differ only in the fitted dependence on their coupling
;     index.
;
; Calling Sequence:
;     spd_geopack_ta15_field, variant, par, ps, x, y, z, bx, by, bz
;
; Inputs:
;     variant: 'B' for TA15B (Boynton index) or 'N' for TA15N (Newell index).
;     par: Pdyn (nPa), IMF By (nT), IMF Bz (nT) and the coupling index in
;         the first four elements: a 10-element vector shared by all
;         points, or an [n, 10] array with one row per point.
;     ps: Dipole tilt (radians), scalar or n-element array.
;     x, y, z: GSM position (Earth radii), scalars or n-element arrays.
;
; Outputs:
;     bx, by, bz: External field (nT); scalars for one point, else
;         n-element arrays.
;
; Notes:
;     Each model parameter is a quadratic function of the coupling index
;     (the 3x23 driver fit of TA_2015_B.f or TA_2015_N.f).
;     The caller removes invalid rows (nonfinite inputs, Pdyn <= 0, negative
;     index). The result for each point equals, bit for bit, a call with
;     that point alone.
;     A single point with one parameter row (field-line tracing) uses the
;     one-point routines, whose setup is cached between calls while PAR[0:3]
;     and PS are unchanged. Arrays are processed in chunks (64 points with
;     one parameter row, 256 with one row per point) to bound memory.
;
; References:
;     Tsyganenko, N. A., and V. A. Andreeva (2015), A forecasting model of
;     the magnetosphere driven by an optimal solar wind coupling function,
;     J. Geophys. Res. Space Physics, 120, 8401-8425, doi:10.1002/2015JA021641.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_ta15_field.pro $
;-

pro spd_geopack_ta15_field, variant, par, ps, x, y, z, bx, by, bz
  compile_opt idl2
  common spd_geopack_ta15_table_cache, tb
  ; The tables are used in place (passed by reference), never copied.
  if n_elements(tb) eq 0 then dummy = spd_geopack_ta15_tables()
  isb = strupcase(variant) eq 'B'
  n = n_elements(x)
  per_row = (n gt 1) && (size(par, /n_dimensions) eq 2) && ((size(par, /dimensions))[0] eq n)
  shared = ~per_row && (n_elements(ps) eq 1)

  if shared && n eq 1 then begin
    ; One point and one parameter row (field-line tracing): the one-point
    ; routines, with the setup cached while the row is unchanged.
    spd_geopack_ta15_cache, isb, tb, par[0], par[1], par[2], par[3], ps[0]
    spd_geopack_ta15_eval1, par[1], par[2], x[0], y[0], z[0], bx, by, bz
    return
  endif

  fit = isb ? tb.fit_b : tb.fit_n
  ; Chunk size: 64 points keeps the [chunk, 700] work arrays in cache; with
  ; per-row parameters the setup per chunk favours larger chunks.
  chunk = shared ? 64L : 256L
  if shared then begin
    ; One parameter row for all points: one setup.
    setup = spd_geopack_ta15_setup(tb, fit, double(par[0]), double(par[1]), $
      double(par[2]), double(par[3]), double(ps[0]))
    ; Expand its per-term vectors once for the full chunks.
    if n ge chunk then spd_geopack_ta15_expand, setup, chunk
  endif
  bx = dblarr(n)
  by = dblarr(n)
  bz = dblarr(n)
  for c0 = 0L, n-1L, chunk do begin
    c1 = (c0 + chunk - 1L) < (n-1L)
    nc = c1 - c0 + 1L
    if nc eq 1 then begin
      ; A single point (last chunk): use the one-point path and its cache.
      k = c0
      if per_row then begin
        p0 = par[k, 0] & p1 = par[k, 1] & p2 = par[k, 2] & p3 = par[k, 3]
      endif else begin
        p0 = par[0] & p1 = par[1] & p2 = par[2] & p3 = par[3]
      endelse
      psk = (n_elements(ps) eq 1) ? ps[0] : ps[k]
      spd_geopack_ta15_cache, isb, tb, p0, p1, p2, p3, psk
      spd_geopack_ta15_eval1, p1, p2, x[k], y[k], z[k], fx, fy, fz
      bx[k] = fx
      by[k] = fy
      bz[k] = fz
      continue
    endif
    xc = double(x[c0:c1])
    yc = double(y[c0:c1])
    zc = double(z[c0:c1])
    if shared then begin
      spd_geopack_ta15_eval, setup, tb, nc, setup.ps, double(par[1]), double(par[2]), $
        xc, yc, zc, fx, fy, fz, nc eq chunk
    endif else begin
      if per_row then begin
        pd = double(par[c0:c1, 0])
        byc = double(par[c0:c1, 1])
        imfc = double(par[c0:c1, 2])
        ic = double(par[c0:c1, 3])
      endif else begin
        pd = replicate(double(par[0]), nc)
        byc = replicate(double(par[1]), nc)
        imfc = replicate(double(par[2]), nc)
        ic = replicate(double(par[3]), nc)
      endelse
      psc = (n_elements(ps) eq 1) ? replicate(double(ps[0]), nc) : double(ps[c0:c1])
      s = spd_geopack_ta15_setup(tb, fit, pd, byc, imfc, ic, psc)
      spd_geopack_ta15_eval, s, tb, nc, psc, byc, imfc, xc, yc, zc, fx, fy, fz, 0b
    endelse
    bx[c0:c1] = fx
    by[c0:c1] = fy
    bz[c0:c1] = fz
  endfor
end
