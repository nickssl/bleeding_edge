;+
; Function:
;     spd_geopack_t01_birk_prep
;
; Purpose:
;     Constants of the selected Birkeland modes, laid out as rows of the
;     column arrays used below. For C modes with cone tables CONE[31, C]
;     (Region NUMB, azimuthal mode MODE) the result holds C, the columns of
;     azimuthal mode 2 (M2COLS, NM2) and a pointer array V of rows:
;       V[0]      level 1 ([1, C], one column per mode): dphi of the region;
;       V[1..29]  level 3 ([1, 10C], five centered-difference stencil blocks
;                 of 2C): coefficient a[i] of R_S and THETA_S (V[10..15] and
;                 V[26..29] hold the squares a[i]^2, as used there);
;       V[30..38] level 2 ([1, 2C], northern cones then southern cones):
;                 a0 = a[0], the current sheet edges tetanm and tetanp =
;                 theta0 -/+ dtheta, and the FIALCOS constants of the sheet
;                 (tgp, fc, tgm2m1 for m = 1, 2) and outer regimes (n3 for
;                 m = 1, 2), computed with the same operations as the
;                 original loop.
;     Pointer dereferences are as fast as local variables in IDL
;     expressions, while structure fields would be copied at each use.
;-

function spd_geopack_t01_birk_prep, cone, numb, mode
  compile_opt idl2

  c = n_elements(numb)
  dphi = dblarr(c)
  dtheta = dblarr(c)
  for i = 0L, c - 1 do begin
    if numb[i] eq 1 then begin
      dphi[i] = 0.055d0
      dtheta[i] = 0.06d0
    endif else begin
      dphi[i] = 0.03d0
      dtheta[i] = 0.09d0
    endelse
  endfor
  k = 2L * c
  a2 = [[cone], [cone]]
  dt2 = [dtheta, dtheta]
  theta0 = reform(a2[30, *])
  tetanp = theta0 + dt2
  tetanm = theta0 - dt2
  tgp = tan(tetanp * 0.5d0)
  tgm = tan(tetanm * 0.5d0)
  tgm2 = tgm * tgm
  tgp2 = tgp * tgp
  fc = 1d0 / (tgp - tgm)
  ; Powers tgm2^m and tgp2^m by repeated multiplication, as in FIALCOS.
  tgm2m = 1d0
  tgp2m = 1d0
  tgm2m1 = dblarr(k, 2)
  n3 = dblarr(k, 2)
  for m = 1, 2 do begin
    tgm2m = tgm2m * tgm2
    tgp2m = tgp2m * tgp2
    fc1 = 1d0 / (2d0 * m + 1d0)
    tgm2m1[*, m - 1] = tgm2m * tgm
    ; Outer regime: t = fc * fc1 * (tgp2m * tgp - tgm2m * tgm) / tm.
    n3[*, m - 1] = fc * fc1 * (tgp2m * tgp - tgm2m * tgm)
  endfor
  mode2 = [mode, mode]
  m2cols = where(mode2 eq 2, nm2)
  v = ptrarr(39)
  v[0] = ptr_new(reform(dphi, 1, c))
  ; Level-3 rows: coefficient a[i] of each column, repeated for the five
  ; stencil blocks; a[10..15] and a[26..29] enter R_S and THETA_S squared.
  for i = 1, 29 do begin
    ai = reform(a2[i, *])
    if (i ge 10 and i le 15) or i ge 26 then ai = ai ^ 2
    v[i] = ptr_new(reform([ai, ai, ai, ai, ai], 1, 5L * k))
  endfor
  v[30] = ptr_new(reform(a2[0, *], 1, k))
  v[31] = ptr_new(reform(tetanm, 1, k))
  v[32] = ptr_new(reform(tetanp, 1, k))
  v[33] = ptr_new(reform(tgp, 1, k))
  v[34] = ptr_new(reform(fc, 1, k))
  v[35] = ptr_new(reform(tgm2m1[*, 0], 1, k))
  v[36] = ptr_new(reform(tgm2m1[*, 1], 1, k))
  v[37] = ptr_new(reform(n3[*, 0], 1, k))
  v[38] = ptr_new(reform(n3[*, 1], 1, k))
  return, {c: c, m2cols: m2cols, nm2: nm2, v: v}
end

;+
; Procedure:
;     spd_geopack_t01_rs_ts
;
; Purpose:
;     Deformed radial coordinate R_S and colatitude THETA_S of the current
;     cones (functions R_S and THETA_S of T01_01) at the [rows, 10C] stencil
;     arrays R, THETA. V is the pointer array of rows (see
;     spd_geopack_t01_birk_prep; V[10..15] and V[26..29] are the squared
;     coefficients), already expanded to the shape of R.
;-

pro spd_geopack_t01_rs_ts, v, r, theta, rs, ts
  compile_opt idl2

  r2 = r ^ 2
  rs = r + *v[1] / r + *v[2] * r / sqrt(r2 + *v[10]) + *v[3] * r / (r2 + *v[11]) + (*v[4] $
    + *v[5] / r + *v[6] * r / sqrt(r2 + *v[12]) + *v[7] * r / (r2 + *v[13])) * cos(theta) + $
    (*v[8] * r / sqrt(r2 + *v[14]) + *v[9] * r / (r2 + *v[15]) ^ 2) * cos(2d0 * theta)
  ts = theta + (*v[16] + *v[17] / r + *v[18] / r2 + *v[19] * r / sqrt(r2 + *v[26])) * $
    sin(theta) + (*v[20] + *v[21] * r / sqrt(r2 + *v[27]) + *v[22] * r / (r2 + *v[28])) * $
    sin(2d0 * theta) + (*v[23] + *v[24] / r + *v[25] * r / (r2 + *v[29])) * sin(3d0 * theta)
end

;+
; Procedure:
;     spd_geopack_t01_fialcos
;
; Purpose:
;     Azimuthal magnetic harmonics across a conical current layer (FIALCOS
;     of T01_01) for [rows, 2C] arrays R, THETA, PHI. Column j uses the
;     harmonic number, sheet colatitude and half-thickness of its mode.
;
;     Inside the cone (theta < tetanm), in the sheet (tetanm <= theta <
;     tetanp) and outside it the potential has different forms; each
;     element is evaluated with the formula of its regime only. The
;     recurrence over m = 1..M is run for m = 1 and 2 for all columns, and
;     each column takes the value of its own M (the original routine
;     returned the last harmonic of its loop).
;-

pro spd_geopack_t01_fialcos, p, v, r, theta, phi, btheta, bphi
  compile_opt idl2

  sinte = sin(theta)
  ro = r * sinte
  coste = cos(theta)
  sinfi = sin(phi)
  cosfi = cos(phi)
  tg = sinte / (1d0 + coste)
  ctg = sinte / (1d0 - coste)
  tgctg = tg + ctg
  ; Regimes: 1 inside the cone, 2 in the current sheet, 3 outside
  ; (V[31] = tetanm, V[32] = tetanp).
  below = theta lt *v[31]
  inner = theta lt *v[32]
  i1 = where(below, n1)
  i2 = where(~below and inner, n2)
  i3 = where(~below and ~inner, n3)
  nall = n_elements(r)
  if n2 gt 0 then begin
    ; Sheet regime constants (tgp, fc, tgm2m1) of the elements concerned.
    tgp = (*v[33])[i2] & fc = (*v[34])[i2] & tgm2m1_1 = (*v[35])[i2] & tgm2m1_2 = (*v[36])[i2]
    tg_2 = tg[i2]
    tg21 = 1d0 + tg_2 * tg_2
  endif
  if n3 gt 0 and n3 lt nall then begin
    n3_1 = (*v[37])[i3] & n3_2 = (*v[38])[i3]
    tgctg_3 = tgctg[i3]
  endif
  cosm1 = 1d0
  sinm1 = 0d0
  tm = 1d0
  for m = 1, 2 do begin
    tm = tm * tg
    ccos = cosm1 * cosfi - sinm1 * sinfi
    ssin = sinm1 * cosfi + cosm1 * sinfi
    cosm1 = ccos
    sinm1 = ssin
    if n1 eq nall then begin
      t = tm
      dtt = 0.5d0 * m * tm * tgctg
    endif else if n3 eq nall then begin
      ; Outer regime: t = fc * fc1 * (tgp2m * tgp - tgm2m * tgm) / tm.
      t = ((m eq 1) ? *v[37] : *v[38]) / tm
      dtt = -t * m * 0.5d0 * tgctg
    endif else begin
      t = make_array(size = size(r))
      dtt = t
      if n1 gt 0 then begin
        tm_1 = tm[i1]
        t[i1] = tm_1
        dtt[i1] = 0.5d0 * m * tm_1 * tgctg[i1]
      endif
      if n3 gt 0 then begin
        t_3 = ((m eq 1) ? n3_1 : n3_2) / tm[i3]
        t[i3] = t_3
        dtt[i3] = -t_3 * m * 0.5d0 * tgctg_3
      endif
      if n2 gt 0 then begin
        tm_2 = tm[i2]
        fc1 = 1d0 / (2d0 * m + 1d0)
        tgm2m1 = (m eq 1) ? tgm2m1_1 : tgm2m1_2
        t[i2] = fc * (tm_2 * (tgp - tg_2) + fc1 * (tm_2 * tg_2 - tgm2m1 / tm_2))
        dtt[i2] = 0.5d0 * m * fc * tg21 * (tm_2 / tg_2 * (tgp - tg_2) - fc1 * (tm_2 - tgm2m1 / $
          (tm_2 * tg_2)))
      endif
    endelse
    btn = m * t * ccos / ro
    bpn = -dtt * ssin / r
    if m eq 1 then begin
      btheta = btn
      bphi = bpn
    endif
  endfor
  ; Columns of azimuthal mode 2 take the second harmonic.
  if p.nm2 gt 0 then begin
    m2 = p.m2cols
    btheta[*, m2] = btn[*, m2]
    bphi[*, m2] = bpn[*, m2]
  endif
  btheta = btheta * 800d0
  bphi = bphi * 800d0
end

;+
; Procedure:
;     spd_geopack_t01_twocones
;
; Purpose:
;     Field of the conjugate northern and southern current cones (TWOCONES,
;     each cone as in ONE_CONE of T01_01) for [rows, C] arrays X, Y, Z (one
;     column per mode). The southern cone is the northern one evaluated at
;     (x, -y, -z); both are evaluated together as [rows, 2C] arrays.
;-

pro spd_geopack_t01_twocones, p, v, x, y, z, bx, by, bz
  compile_opt idl2

  ; Use centered spatial derivatives for the deformed current cone.
  dr = 1d-06
  dt = 1d-06
  c = p.c
  k = 2L * c
  xx = [[x], [x]]
  yy = [[y], [-y]]
  zz = [[z], [-z]]
  rho2 = xx ^ 2 + yy ^ 2
  rho = sqrt(rho2)
  r = sqrt(rho2 + zz ^ 2)
  theta = atan(rho, zz)
  phi = atan(yy, xx)
  ; R_S and THETA_S at (r, theta) and the four difference stencil points.
  spd_geopack_t01_rs_ts, v, [[r], [r + dr], [r - dr], [r], [r]], $
    [[theta], [theta], [theta], [theta + dt], [theta - dt]], rs5, ts5
  rs = rs5[*, 0:k - 1]
  thetas = ts5[*, 0:k - 1]
  spd_geopack_t01_fialcos, p, v, rs, thetas, phi, btast, bfast
  drsdr = (rs5[*, k:2 * k - 1] - rs5[*, 2 * k:3 * k - 1]) / (2d0 * dr)
  drsdt = (rs5[*, 3 * k:4 * k - 1] - rs5[*, 4 * k:5 * k - 1]) / (2d0 * dt)
  dtsdr = (ts5[*, k:2 * k - 1] - ts5[*, 2 * k:3 * k - 1]) / (2d0 * dr)
  dtsdt = (ts5[*, 3 * k:4 * k - 1] - ts5[*, 4 * k:5 * k - 1]) / (2d0 * dt)
  stsst = sin(thetas) / sin(theta)
  rsr = rs / r
  br = -rsr / r * stsst * btast * drsdt
  btheta = rsr * stsst * btast * drsdr
  bphi = rsr * bfast * (drsdr * dtsdt - drsdt * dtsdr)
  s = rho / r
  cc = zz / r
  sf = yy / rho
  cf = xx / rho
  be = br * s + btheta * cc
  ; V[30] = a0, the amplitude of each cone.
  bxc = *v[30] * (be * cf - bphi * sf)
  byc = *v[30] * (be * sf + bphi * cf)
  bzc = *v[30] * (br * cc - btheta * s)
  ; North minus/plus south, as TWOCONES combines them.
  bx = bxc[*, 0:c - 1] - bxc[*, c:k - 1]
  by = byc[*, 0:c - 1] + byc[*, c:k - 1]
  bz = bzc[*, 0:c - 1] + bzc[*, c:k - 1]
end

;+
; Procedure:
;     spd_geopack_t01_birk_1n2
;
; Purpose:
;     Field of the selected azimuthal modes of the Birkeland current regions
;     (BIRK_1N2 of T01_01), one column per mode: the current cones are
;     evaluated in coordinates scaled by XKAPPA and shifted in azimuth by
;     the tilt-dependent angle PSIAS and the rho-dependent BRACK term.
;
;     x, y, z: scalars (one point) or n-element arrays; ps likewise or a
;     scalar; xk: [rows, C] scaling factor of each mode's region.
;
; Keywords:
;     r1rh_floor: Clip (Rsc-1)/RH at zero, as SUBROUTINE BIRK_1N2 of T01_01 does
;         since Tsyganenko's correction (IRBEM release updated 23 May 2012). The
;         T01 storm and TS04 sources do not contain this correction.
;-

pro spd_geopack_t01_birk_1n2, p, ps, x, y, z, xk, bx, by, bz, r1rh_floor = r1rh_floor
  compile_opt idl2

  beta = 0.9d0
  rh = 10d0
  eps = 3d0
  b = 0.5d0
  rho_0 = 7d0
  c = p.c
  n = n_elements(x)
  if n gt 1 then begin
    ; n points: expand the constant rows to [n, K] for this call.
    v = ptrarr(39)
    for i = 0, 38 do v[i] = ptr_new(rebin(*p.v[i], n, n_elements(*p.v[i])))
    xx = rebin(x, n, c) & yy = rebin(y, n, c) & zz = rebin(z, n, c)
    pss = (n_elements(ps) gt 1) ? rebin(ps, n, c) : ps
  endif else begin
    v = p.v
    xx = x & yy = y & zz = z & pss = ps
  endelse
  xsc = xx * xk
  ysc = yy * xk
  zsc = zz * xk
  rho = sqrt(xsc ^ 2 + zsc ^ 2)
  rsc = sqrt(xsc ^ 2 + ysc ^ 2 + zsc ^ 2)
  ; The azimuthal displacement saturates at large cylindrical radius.
  rho2 = rho_0 ^ 2
  phi = atan(-zsc, xsc)
  ; phi = 0 where xsc = zsc = 0, as in the original.
  w = where(xsc eq 0d0 and zsc eq 0d0, nw)
  if nw gt 0 then phi[w] = 0d0
  sphic = sin(phi)
  cphic = cos(phi)
  rhosq = rho ^ 2
  ; V[0] = dphi of each mode's region.
  brack = *v[0] + b * rho2 / (rho2 + 1d0) * (rhosq - 1d0) / (rho2 + rhosq)
  r1rh = (rsc - 1d0) / rh
  ; T01_01: avoid negative R1RH close to Earth at abnormally low solar wind pressure.
  if keyword_set(r1rh_floor) then r1rh = r1rh > 0d0
  ; Common subexpressions of PSIAS and its derivatives (same values as the
  ; repeated expressions of the original).
  r1rh_eps = r1rh ^ eps
  bps = beta * pss
  psias = bps / (1d0 + r1rh_eps) ^ (1d0 / eps)
  phis = phi - brack * sphic - psias
  dphisphi = 1d0 - brack * cphic
  bpsr = bps * r1rh ^ (eps - 1d0)
  den = rh * rsc * (1d0 + r1rh_eps) ^ (1d0 / eps + 1d0)
  dphisrho = -2d0 * b * rho2 * rho / (rho2 + rhosq) ^ 2 * sphic + bpsr * rho / den
  dphisdy = bpsr * ysc / den
  sphics = sin(phis)
  cphics = cos(phis)
  xs = rho * cphics
  zs = -rho * sphics
  spd_geopack_t01_twocones, p, v, xs, ysc, zs, bxs, byas, bzs
  if n gt 1 then ptr_free, v
  brhoas = bxs * cphics - bzs * sphics
  bphias = -bxs * sphics - bzs * cphics
  brho_s = brhoas * dphisphi * xk
  bphi_s = (bphias - rho * (byas * dphisdy + brhoas * dphisrho)) * xk
  by_s = byas * dphisphi * xk
  bx = brho_s * cphic - bphi_s * sphic
  by = by_s
  bz = -brho_s * sphic - bphi_s * cphic
end

;+
; Procedure:
;     spd_geopack_t01_birk_tot
;
; Purpose:
;     Shielded Region 1 and Region 2 Birkeland current fields, two modes each
;     (BIRK_TOT of T01_01), shared by T01, T01_S and TS04.
;
; Calling Sequence:
;     spd_geopack_t01_birk_tot, iopb, ps, x, y, z, xkappa1, xkappa2, bx11, by11, bz11, $
;       bx12, by12, bz12, bx21, by21, bz21, bx22, by22, bz22 [, /r1rh_floor]
;
; Inputs:
;     iopb: 0 all modes, 1 Region 1 only, 2 Region 2 only (others give 0).
;     ps: Dipole tilt (radians), scalar or one value per point.
;     x, y, z: Position(s) (scaled GSM); scalars or n-element arrays.
;     xkappa1, xkappa2: Scaling factors of Region 1 and Region 2 (scalars or
;         one value per point).
;
; Outputs:
;     bxIJ, byIJ, bzIJ: Field of Region I, mode J including its shielding
;         field; scalars for one point or n-element arrays.
;
; Notes:
;     Each mode (BIRK_1N2) is a pair of conical current sheets (TWOCONES of
;     ONE_CONE with the FIALCOS harmonics) mapped through a deformation of
;     the spherical coordinates (R_S, THETA_S), whose partial derivatives
;     are taken by centered differences. This version evaluates everything
;     for all selected modes, both cones and all five difference stencil
;     points as one array (columns), and for all points at once (rows),
;     instead of about a hundred small routine calls per point. The per-element
;     formulas are those of the original scalar code and every sum keeps its
;     order, so the results are bitwise identical. Constants derived from
;     the coefficient tables are computed once when the tables are loaded.
;
; Keywords:
;     r1rh_floor: Clip (Rsc-1)/RH at zero in BIRK_1N2, as in the corrected
;         T01_01 (IRBEM release of 23 May 2012). Set by T01 only.
;     skip_mode2: Compute only the first azimuthal mode of each region
;         (bx12..bz22 are returned as 0). TS04 sets it, since its field
;         combination (T04_s) does not use the second modes.
;     rc_x_sc: (IOPB = 0 only) the ring current shielding parameters
;         [sc_sy - 1, sc_pr - 1] (2 values, or [n, 2]): the shielding sums
;         of the symmetric and partial ring currents are then computed in
;         the same call as the Birkeland ones and returned in RC_BX, RC_BY,
;         RC_BZ ([n, 2], unscaled) for spd_geopack_t01_full_rc.
;     storm: With RC_X_SC: use the storm-time (T01_S) symmetric ring
;         current shielding table.
;
; License:
;     IDL port of the T01 module of the Python geopack package of Sheng Tian
;     (MIT License, Copyright (c) 2018 Sheng Tian; full notice in
;     spd_geopack_t01_field.pro).
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_t01_birk_tot.pro $
;-

pro spd_geopack_t01_birk_tot, iopb, ps, x, y, z, xkappa1, xkappa2, bx11, by11, bz11, bx12, by12, $
  bz12, bx21, by21, bz21, bx22, by22, bz22, r1rh_floor = r1rh_floor, skip_mode2 = skip_mode2, $
  rc_x_sc = rc_x_sc, rc_bx = rc_bx, rc_by = rc_by, rc_bz = rc_bz, storm = storm
  compile_opt idl2
  common spd_geopack_t01_birk_tot_tables, table_sh11, table_sh12, table_sh21, table_sh22, $
    cone0, cone1, cone2, cone3, cone4, cone5, shl0, shl1, shl2, shl3, shl4, shl5, $
    shl_rc0, shl_rc0_storm, shl_rc3
  common spd_geopack_t01_birk_1n2_tables, table_a11, table_a12, table_a21, table_a22

  if n_elements(shl_rc3) eq 0 then begin
    ; Load all tables, then derive the constants of the six mode
    ; selections; publish everything together.
    sh11 = spd_geopack_model_coeff('t01_birk_tot_sh11', 86, /zero_based)
    sh12 = spd_geopack_model_coeff('t01_birk_tot_sh12', 86, /zero_based)
    sh21 = spd_geopack_model_coeff('t01_birk_tot_sh21', 86, /zero_based)
    sh22 = spd_geopack_model_coeff('t01_birk_tot_sh22', 86, /zero_based)
    a11 = spd_geopack_model_coeff('t01_birk_1n2_a11', 31, /zero_based)
    a12 = spd_geopack_model_coeff('t01_birk_1n2_a12', 31, /zero_based)
    a21 = spd_geopack_model_coeff('t01_birk_1n2_a21', 31, /zero_based)
    a22 = spd_geopack_model_coeff('t01_birk_1n2_a22', 31, /zero_based)
    ; Ring current shielding tables, for the shielding of both current
    ; systems in one call (RC_X_SC).
    sy = spd_geopack_model_coeff('t01_full_rc_c_sy', 86, /zero_based)
    sy_storm = spd_geopack_model_coeff('t01s_full_rc_s_c_sy', 86, /zero_based)
    pr = spd_geopack_model_coeff('t01_full_rc_c_pr', 86, /zero_based)
    resolve_routine, 'spd_geopack_t01_birk_shl', /no_recompile
    numb = [1L, 1L, 2L, 2L]
    mode = [1L, 2L, 1L, 2L]
    cone = [[a11], [a12], [a21], [a22]]
    shl = [[sh11], [sh12], [sh21], [sh22]]
    ; Selections (indices into 11, 12, 21, 22), in the order of ISET below.
    sel = list([0, 1, 2, 3], [0, 1], [2, 3], [0, 2], [0], [2])
    cs = list()
    ss = list()
    foreach k, sel do begin
      cs.add, spd_geopack_t01_birk_prep(cone[*, k], numb[k], mode[k])
      ss.add, spd_geopack_t01_shl_prep(shl[*, k])
    endforeach
    rc0 = spd_geopack_t01_shl_prep([[shl], [sy], [pr]])
    rc0_storm = spd_geopack_t01_shl_prep([[shl], [sy_storm], [pr]])
    rc3 = spd_geopack_t01_shl_prep([[shl[*, [0, 2]]], [sy], [pr]])
    table_sh11 = sh11 & table_sh12 = sh12 & table_sh21 = sh21 & table_sh22 = sh22
    table_a11 = a11 & table_a12 = a12 & table_a21 = a21 & table_a22 = a22
    cone0 = cs[0] & cone1 = cs[1] & cone2 = cs[2] & cone3 = cs[3] & cone4 = cs[4] & cone5 = cs[5]
    shl0 = ss[0] & shl1 = ss[1] & shl2 = ss[2] & shl3 = ss[3] & shl4 = ss[4] & shl5 = ss[5]
    shl_rc0 = rc0 & shl_rc0_storm = rc0_storm & shl_rc3 = rc3
  endif
  bx11 = 0d0
  by11 = 0d0
  bz11 = 0d0
  bx12 = 0d0
  by12 = 0d0
  bz12 = 0d0
  bx21 = 0d0
  by21 = 0d0
  bz21 = 0d0
  bx22 = 0d0
  by22 = 0d0
  bz22 = 0d0
  ; Region 1 for IOPB 0 or 1, Region 2 for IOPB 0 or 2. TS04 uses only
  ; the first azimuthal mode of each region (SKIP_MODE2): the second modes
  ; are then not computed (their outputs stay 0).
  skip = keyword_set(skip_mode2)
  if iopb eq 0d0 then begin
    iset = skip ? 3 : 0
    modes = skip ? [11, 21] : [11, 12, 21, 22]
  endif else if iopb eq 1d0 then begin
    iset = skip ? 4 : 1
    modes = skip ? [11] : [11, 12]
  endif else if iopb eq 2d0 then begin
    iset = skip ? 5 : 2
    modes = skip ? [21] : [21, 22]
  endif else return
  c = n_elements(modes)
  n = n_elements(x)
  with_rc = n_elements(rc_x_sc) gt 0
  if with_rc && iset ne 0 && iset ne 3 then message, 'RC_X_SC needs IOPB = 0.'
  ; Scaling factor of each mode's region (columns) and the shielding
  ; parameter X_SC of each table: Region 1 xkappa1 - 1.1, Region 2
  ; xkappa2 - 1 (then the ring current values RC_X_SC, if given).
  per_point = n gt 1 and (n_elements(xkappa1) gt 1 or n_elements(xkappa2) gt 1 or $
    (with_rc && n_elements(rc_x_sc) gt 2))
  nt = with_rc ? c + 2 : c
  if per_point then x_sc = dblarr(n, nt) else x_sc = dblarr(nt)
  xk = dblarr(1, c)
  x_sc1 = xkappa1 - 1.1d0
  x_sc2 = xkappa2 - 1d0
  if per_point then begin
    xk = dblarr(n, c)
    for i = 0, c - 1 do begin
      if modes[i] lt 20 then begin
        xk[*, i] = xkappa1 & x_sc[*, i] = x_sc1
      endif else begin
        xk[*, i] = xkappa2 & x_sc[*, i] = x_sc2
      endelse
    endfor
    if with_rc then begin
      if n_elements(rc_x_sc) eq 2 then begin
        x_sc[*, c] = rc_x_sc[0]
        x_sc[*, c + 1] = rc_x_sc[1]
      endif else x_sc[*, c:*] = rc_x_sc
    endif
  endif else begin
    for i = 0, c - 1 do begin
      if modes[i] lt 20 then begin
        xk[i] = xkappa1 & x_sc[i] = x_sc1
      endif else begin
        xk[i] = xkappa2 & x_sc[i] = x_sc2
      endelse
    endfor
    if with_rc then x_sc[c:*] = rc_x_sc
    if n gt 1 then xk = rebin(xk, n, c)
  endelse
  ; (The constant sets are passed by reference, without copying.)
  case iset of
    0: begin
      spd_geopack_t01_birk_1n2, cone0, ps, x, y, z, xk, fx, fy, fz, r1rh_floor = r1rh_floor
      if ~with_rc then spd_geopack_t01_birk_shl, shl0, ps, x_sc, x, y, z, hx, hy, hz $
      else if keyword_set(storm) then spd_geopack_t01_birk_shl, shl_rc0_storm, ps, x_sc, x, y, z, hx, hy, hz $
      else spd_geopack_t01_birk_shl, shl_rc0, ps, x_sc, x, y, z, hx, hy, hz
    end
    1: begin
      spd_geopack_t01_birk_1n2, cone1, ps, x, y, z, xk, fx, fy, fz, r1rh_floor = r1rh_floor
      spd_geopack_t01_birk_shl, shl1, ps, x_sc, x, y, z, hx, hy, hz
    end
    2: begin
      spd_geopack_t01_birk_1n2, cone2, ps, x, y, z, xk, fx, fy, fz, r1rh_floor = r1rh_floor
      spd_geopack_t01_birk_shl, shl2, ps, x_sc, x, y, z, hx, hy, hz
    end
    3: begin
      spd_geopack_t01_birk_1n2, cone3, ps, x, y, z, xk, fx, fy, fz, r1rh_floor = r1rh_floor
      if with_rc then spd_geopack_t01_birk_shl, shl_rc3, ps, x_sc, x, y, z, hx, hy, hz $
      else spd_geopack_t01_birk_shl, shl3, ps, x_sc, x, y, z, hx, hy, hz
    end
    4: begin
      spd_geopack_t01_birk_1n2, cone4, ps, x, y, z, xk, fx, fy, fz, r1rh_floor = r1rh_floor
      spd_geopack_t01_birk_shl, shl4, ps, x_sc, x, y, z, hx, hy, hz
    end
    5: begin
      spd_geopack_t01_birk_1n2, cone5, ps, x, y, z, xk, fx, fy, fz, r1rh_floor = r1rh_floor
      spd_geopack_t01_birk_shl, shl5, ps, x_sc, x, y, z, hx, hy, hz
    end
  endcase
  ; Each mode: cone field plus its shielding field ([n, c] at once).
  if with_rc then begin
    ; Raw ring current shielding sums for spd_geopack_t01_full_rc.
    rc_bx = hx[*, c:*]
    rc_by = hy[*, c:*]
    rc_bz = hz[*, c:*]
    bx = fx + hx[*, 0:c - 1]
    by = fy + hy[*, 0:c - 1]
    bz = fz + hz[*, 0:c - 1]
  endif else begin
    bx = fx + hx
    by = fy + hy
    bz = fz + hz
  endelse
  ; Hand out the columns (modes in the order of MODES).
  if n eq 1 then begin
    case iset of
      0: begin
        bx11 = bx[0] & by11 = by[0] & bz11 = bz[0] & bx12 = bx[1] & by12 = by[1] & bz12 = bz[1]
        bx21 = bx[2] & by21 = by[2] & bz21 = bz[2] & bx22 = bx[3] & by22 = by[3] & bz22 = bz[3]
      end
      3: begin
        bx11 = bx[0] & by11 = by[0] & bz11 = bz[0] & bx21 = bx[1] & by21 = by[1] & bz21 = bz[1]
      end
      1: begin
        bx11 = bx[0] & by11 = by[0] & bz11 = bz[0] & bx12 = bx[1] & by12 = by[1] & bz12 = bz[1]
      end
      2: begin
        bx21 = bx[0] & by21 = by[0] & bz21 = bz[0] & bx22 = bx[1] & by22 = by[1] & bz22 = bz[1]
      end
      4: begin
        bx11 = bx[0] & by11 = by[0] & bz11 = bz[0]
      end
      5: begin
        bx21 = bx[0] & by21 = by[0] & bz21 = bz[0]
      end
    endcase
    return
  endif
  for i = 0, c - 1 do begin
    bxi = bx[*, i] & byi = by[*, i] & bzi = bz[*, i]
    case modes[i] of
      11: begin
        bx11 = bxi & by11 = byi & bz11 = bzi
      end
      12: begin
        bx12 = bxi & by12 = byi & bz12 = bzi
      end
      21: begin
        bx21 = bxi & by21 = byi & bz21 = bzi
      end
      22: begin
        bx22 = bxi & by22 = byi & bz22 = bzi
      end
    endcase
  endfor
end
