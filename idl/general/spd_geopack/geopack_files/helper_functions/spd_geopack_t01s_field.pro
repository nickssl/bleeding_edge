;+
; Procedure:
;     spd_geopack_t01s_field
;
; Purpose:
;     External magnetic field of the storm-time T01 model (T01_S) at one or
;     more GSM positions, including the magnetopause transition layer.
;
; Calling Sequence:
;     spd_geopack_t01s_field, parmod, x, y, z, bx, by, bz, ps=ps
;
; Inputs:
;     parmod: Pdyn (nPa), Dst (nT), IMF By and Bz (nT), G2 and G3 in the first six elements:
;         a 10-element vector shared by all points, or an [n, 10] array
;         whose row k belongs to point k.
;     x, y, z: GSM position (Earth radii), scalars or n-element arrays.
;
; Outputs:
;     bx, by, bz: External field (nT), n-element arrays (scalars for
;         scalar input).
;
; Keywords:
;     ps: Dipole tilt (radians), default 0; a scalar or one value per point.
;
; Notes:
;     The result for each point is bitwise identical to evaluating that
;     point alone: all formulas are applied element by element, and the
;     final weighted sum of the ten current systems keeps the original
;     matrix product FIELD # WEIGHTS per point (IDL's # does not add in a
;     plain sequential order, so it is not replaced by a vectorized sum).
;
; References:
;     Tsyganenko, N. A., H. J. Singer and J. C. Kasper (2003), Storm-time
;     distortion of the inner magnetosphere: How severe can it get?,
;     J. Geophys. Res., 108(A5), 1209, doi:10.1029/2002JA009808.
;     Fit parameters from t01_s.f of IRBEM; see coef/coef_readme.txt.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_t01s_field.pro $
;-

pro spd_geopack_t01s_field, parmod, x, y, z, bx, by, bz, ps=ps
  compile_opt idl2
  common spd_geopack_t01s_driver_fit, fit
  if n_elements(fit) eq 0 then begin
    ; The tail unwarping helper lives in the file of spd_geopack_t01_dipole_01.
    resolve_routine, 'spd_geopack_t01_dipole_01', /no_recompile
    fit = spd_geopack_model_coeff('t01s_t01_s_a', 51, /zero_based)
  endif
  a = fit
  n = n_elements(x)
  ; One point: true scalars; n points: per-point n-element arrays.
  if n eq 1 then begin
    xv = x[0] & yv = y[0] & zv = z[0]
  endif else begin
    xv = double(x) & yv = double(y) & zv = double(z)
  endelse
  if n_elements(ps) eq 0 then tilt = 0d0 else if n_elements(ps) eq 1 then tilt = ps[0] else tilt = ps
  if size(parmod, /n_dimensions) eq 2 && n gt 1 then begin
    pdyn = parmod[*, 0] & dst1 = parmod[*, 1] & byimf = parmod[*, 2] & bzimf = parmod[*, 3]
    g2 = parmod[*, 4] & g3 = parmod[*, 5]
  endif else begin
    pv = (size(parmod, /n_dimensions) eq 2) ? reform(parmod[0, *]) : parmod
    pdyn = pv[0] & dst1 = pv[1] & byimf = pv[2] & bzimf = pv[3] & g2 = pv[4] & g3 = pv[5]
  endelse
  dst = 0.8d0*dst1 - 13d0*sqrt(pdyn)

  pressure = pdyn/2d0
  scale = pressure^a[38]
  r = sqrt(xv^2+yv^2+zv^2)
  sn = sin(tilt)
  ; Remove the tail bend iteratively; the local tilt depends on the mapped
  ; height (hinge a[39] - 5.2 (v/r)^2). The shared helper uses the same
  ; operations (a + (-5.2) t equals a - 5.2 t exactly) and stops each
  ; point when its change |du| + |dv| is no longer > 1e-6.
  spd_geopack_t01_unwarp_iter, a[39], -5.2d0, sn, xv, zv, r, u, v
  ; Magnetopause ellipsoid: sigma is the sum of the distances to its foci.
  semi = 34.586d0/scale
  focus = (u + semi - 3.4397d0/scale) > 0d0
  rho2 = yv^2+v^2
  sigma = (sqrt((focus-semi)^2+rho2) + sqrt((focus+semi)^2+rho2))/(2d0*semi)
  blend = ((1.201d0-sigma)/0.01d0 > 0d0) < 1d0

  ; IMF leakage: half_clock = (1 - cos(clock angle))/2, 0 without IMF.
  bt = sqrt(byimf^2+bzimf^2)
  if n_elements(bt) eq 1 then begin
    half_clock = 0d0
    if bt gt 0d0 then half_clock = 0.5d0*(1d0-bzimf/bt)
  endif else begin
    half_clock = dblarr(n)
    pos = where(bt gt 0d0, npos)
    if npos gt 0 then half_clock[pos] = 0.5d0*(1d0-bzimf[pos]/bt[pos])
  endelse
  leak = a[23] + a[24]*half_clock

  inx = dblarr(n) & iny = dblarr(n) & inz = dblarr(n)
  ins = where(blend gt 0d0, nin)
  ; A single selected point is indexed with a scalar subscript, so that
  ; its values are scalars (a 1-element array would truncate the [1, K]
  ; arrays of the current systems).
  if nin eq 1 then ins = ins[0]
  if nin gt 0 then begin
    ; Points with an internal contribution and their parameters.
    if nin eq n then begin
      tl = tilt & xs = xv & ys = yv & zs = zv & sc = scale & pr = pressure & pd = pdyn
      ds = dst & gg2 = g2 & gg3 = g3 & by_i = byimf & bz_i = bzimf & lk = leak
    endif else begin
      tl = (n_elements(tilt) gt 1) ? tilt[ins] : tilt
      xs = xv[ins] & ys = yv[ins] & zs = zv[ins]
      sc = (n_elements(scale) gt 1) ? scale[ins] : scale
      pr = (n_elements(pressure) gt 1) ? pressure[ins] : pressure
      pd = (n_elements(pdyn) gt 1) ? pdyn[ins] : pdyn
      ds = (n_elements(dst) gt 1) ? dst[ins] : dst
      gg2 = (n_elements(g2) gt 1) ? g2[ins] : g2
      gg3 = (n_elements(g3) gt 1) ? g3[ins] : g3
      by_i = (n_elements(byimf) gt 1) ? byimf[ins] : byimf
      bz_i = (n_elements(bzimf) gt 1) ? bzimf[ins] : bzimf
      lk = (n_elements(leak) gt 1) ? leak[ins] : leak
    endelse
    level = abs(ds) > 20d0
    ; Nonlinear parameters of the current systems (scalars or per point).
    dxshift1 = a[25] + a[26]*gg2/sqrt(1d0+(gg2/40d0)^2)
    sc_sy = sc*a[29]*(20d0/level)^a[30]
    sc_pr = sc*a[31]*(20d0/level)^a[32]
    xkappa1 = a[34]*(level/20d0)^a[35]
    xkappa2 = a[36]*(level/20d0)^a[37]
    rx = sc * xs
    ry = sc * ys
    rz = sc * zs
    spd_geopack_t01_shlcar3x3_01, rx, ry, rz, tl, fx, fy, fz
    sc3 = sc^3
    spd_geopack_t01_deformed, 0, tl, rx, ry, rz, a[39], a[40], dxshift1, 0d0, a[27], a[28], $
      tx1, ty1, tz1, tx2, ty2, tz2
    ; Birkeland currents; the shielding fields of the ring currents are
    ; computed in the same call (RC_X_SC) and passed on to FULL_RC.
    if n_elements(sc_sy) gt 1 then rc_x_sc = [[sc_sy - 1d0], [sc_pr - 1d0]] $
    else rc_x_sc = [sc_sy - 1d0, sc_pr - 1d0]
    spd_geopack_t01_birk_tot, 0, tl, rx, ry, rz, xkappa1, xkappa2, b11x, b11y, b11z, b12x, b12y, $
      b12z, b21x, b21y, b21z, b22x, b22y, b22z, rc_x_sc = rc_x_sc, rc_bx = rc_bx, rc_by = rc_by, $
      rc_bz = rc_bz, /storm
    spd_geopack_t01_full_rc, 0, tl, rx, ry, rz, sc_sy, sc_pr, a[33], sx1, sy1, sz1, sx2, sy2, sz2, $
      /storm, rc_bx = rc_bx, rc_by = rc_by, rc_bz = rc_bz

    ; Amplitudes saturate with G2 (tail, Birkeland) and G3 (partial ring current).
    cutoff = a[43:49]
    sat0 = gg2*cutoff[0]/sqrt(gg2^2 + cutoff[0]^2)
    sat1 = gg2*cutoff[1]/sqrt(gg2^2 + cutoff[1]^2)
    sat2 = gg3*cutoff[2]/sqrt(gg3^2 + cutoff[2]^2)
    sat3 = gg2*cutoff[3]/sqrt(gg2^2 + cutoff[3]^2)
    sat4 = gg2*cutoff[4]/sqrt(gg2^2 + cutoff[4]^2)
    sat5 = gg2*cutoff[5]/sqrt(gg2^2 + cutoff[5]^2)
    sat6 = gg2*cutoff[6]/sqrt(gg2^2 + cutoff[6]^2)
    tail1 = a[1] + a[2]*pr^a[41] + a[3]*sat0 + a[4]*ds
    tail2 = a[5] + a[6]*pr^a[42] + a[7]*sat1 + a[8]*ds
    ring1 = a[9] + a[10]*ds + a[11]*sqrt(pd)
    ring2 = a[12] + a[13]*sat2 + a[14]*sqrt(pd)
    fac1 = a[15] + a[16]*sat3
    fac2 = a[17] + a[18]*sat4
    fac3 = a[19] + a[20]*sat5
    fac4 = a[21] + a[22]*sat6
    ; Weighted sum of the ten fields, FIELD # WEIGHTS for each point as in
    ; the original (FIELD[*, j] is the field of current system j).
    if nin eq 1 then begin
      field = [[sc3*[fx[0],fy[0],fz[0]]], [tx1[0],ty1[0],tz1[0]], [tx2[0],ty2[0],tz2[0]], $
        [sx1[0],sy1[0],sz1[0]], [sx2[0],sy2[0],sz2[0]], [b11x[0],b11y[0],b11z[0]], $
        [b12x[0],b12y[0],b12z[0]], [b21x[0],b21y[0],b21z[0]], [b22x[0],b22y[0],b22z[0]], $
        [0d0,by_i[0],bz_i[0]]]
      inner = reform(field # [a[0],tail1[0],tail2[0],ring1[0],ring2[0],fac1[0],fac2[0],fac3[0], $
        fac4[0],lk[0]])
      ix = inner[0] & iy = inner[1] & iz = inner[2]
    endif else begin
      one = replicate(1d0, nin)
      ; field[c, j, k] for point k; weights[j, k] (shared values repeated).
      field = dblarr(3, 10, nin)
      field[0, 0, *] = sc3*fx & field[1, 0, *] = sc3*fy & field[2, 0, *] = sc3*fz
      field[0, 1, *] = tx1 & field[1, 1, *] = ty1 & field[2, 1, *] = tz1
      field[0, 2, *] = tx2 & field[1, 2, *] = ty2 & field[2, 2, *] = tz2
      field[0, 3, *] = sx1 & field[1, 3, *] = sy1 & field[2, 3, *] = sz1
      field[0, 4, *] = sx2 & field[1, 4, *] = sy2 & field[2, 4, *] = sz2
      field[0, 5, *] = b11x & field[1, 5, *] = b11y & field[2, 5, *] = b11z
      field[0, 6, *] = b12x & field[1, 6, *] = b12y & field[2, 6, *] = b12z
      field[0, 7, *] = b21x & field[1, 7, *] = b21y & field[2, 7, *] = b21z
      field[0, 8, *] = b22x & field[1, 8, *] = b22y & field[2, 8, *] = b22z
      field[1, 9, *] = by_i * one & field[2, 9, *] = bz_i * one
      w = dblarr(10, nin)
      w[0, *] = a[0] * one
      w[1, *] = tail1 * one & w[2, *] = tail2 * one & w[3, *] = ring1 * one
      w[4, *] = ring2 * one & w[5, *] = fac1 * one & w[6, *] = fac2 * one
      w[7, *] = fac3 * one & w[8, *] = fac4 * one & w[9, *] = lk * one
      ix = dblarr(nin) & iy = ix & iz = ix
      for k = 0L, nin - 1 do begin
        inner = field[*, *, k] # w[*, k]
        ix[k] = inner[0] & iy[k] = inner[1] & iz[k] = inner[2]
      endfor
    endelse
    if nin eq n then begin
      inx[*] = ix & iny[*] = iy & inz[*] = iz
    endif else begin
      inx[ins] = ix & iny[ins] = iy & inz[ins] = iz
    endelse
  endif

  ; Transition layer and outside: blend with IMF leakage minus the dipole.
  bx = inx & by = iny & bz = inz
  mix = where(blend lt 1d0, nmix)
  if nmix gt 0 then begin
    if nmix eq n then begin
      bl = blend & lk = leak & by_m = byimf & bz_m = bzimf & tl = tilt
      xs = xv & ys = yv & zs = zv & ix = inx & iy = iny & iz = inz
    endif else begin
      bl = blend[mix]
      lk = (n_elements(leak) gt 1) ? leak[mix] : leak
      by_m = (n_elements(byimf) gt 1) ? byimf[mix] : byimf
      bz_m = (n_elements(bzimf) gt 1) ? bzimf[mix] : bzimf
      tl = (n_elements(tilt) gt 1) ? tilt[mix] : tilt
      xs = xv[mix] & ys = yv[mix] & zs = zv[mix]
      ix = inx[mix] & iy = iny[mix] & iz = inz[mix]
    endelse
    spd_geopack_t01_dipole_01, tl, xs, ys, zs, dx, dy, dz
    ex = bl*ix + (1d0-bl)*(lk*0d0 - dx)
    ey = bl*iy + (1d0-bl)*(lk*by_m - dy)
    ez = bl*iz + (1d0-bl)*(lk*bz_m - dz)
    if nmix eq n then begin
      bx[*] = ex & by[*] = ey & bz[*] = ez
    endif else begin
      bx[mix] = ex & by[mix] = ey & bz[mix] = ez
    endelse
  endif
  if n eq 1 then begin
    bx = bx[0]
    by = by[0]
    bz = bz[0]
  endif
end
