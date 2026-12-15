;+
; Procedure:
;     spd_geopack_t01_taildisk_01
;
; Purpose:
;     Field of the finite-thickness tail current disk (TAILDISK of T01_01):
;     a sum of five fitted basis functions (amplitudes F, radii B, thickness
;     offsets C).
;
;     The inputs are scalars (one disk at one point) or m-element arrays
;     (several disks/points: e.g. both tail modes of one point, m = 2). All
;     elements and the five basis functions are evaluated as one [m, 5]
;     array; the five terms of each element are added in order by TOTAL
;     along the basis dimension. Repeated subexpressions (rho + b, dzeta + c)
;     are computed once (same values).
;-

pro spd_geopack_t01_taildisk_01, d0, deltadx, deltady, x, y, z, dbx, dby, dbz
  compile_opt idl2
  common spd_geopack_t01_taildisk_01_tables, table_b, table_c, table_f, rows

  if n_elements(table_f) eq 0 || n_elements(table_b) eq 0 || n_elements(table_c) eq 0 then begin
    f = spd_geopack_model_coeff('t01_taildisk_01_f', 5, /zero_based)
    b = spd_geopack_model_coeff('t01_taildisk_01_b', 5, /zero_based)
    c = spd_geopack_model_coeff('t01_taildisk_01_c', 5, /zero_based)
    ; [1, 5] rows of the basis constants, and [2, 5] arrays for two
    ; elements (both tail modes of one point) with the index array that
    ; expands a 2-element vector to [2, 5].
    rows = {f: reform(f, 1, 5), b: reform(b, 1, 5), c: reform(c, 1, 5), $
      f2: rebin(reform(f, 1, 5), 2, 5), b2: rebin(reform(b, 1, 5), 2, 5), $
      c2: rebin(reform(c, 1, 5), 2, 5), i2: rebin(lindgen(2), 2, 5)}
    table_f = f
    table_b = b
    table_c = c
  endif
  m = n_elements(x)
  rho = sqrt(x ^ 2 + y ^ 2)
  ; Radius derivatives vanish by symmetry at the disk axis.
  if m eq 1 then begin
    if rho eq 0d0 then begin
      drhodx = 0d0
      drhody = 0d0
    endif else begin
      drhodx = x / rho
      drhody = y / rho
    endelse
  endif else begin
    off = where(rho ne 0d0, noff)
    if noff eq m then begin
      drhodx = x / rho
      drhody = y / rho
    endif else begin
      drhodx = dblarr(m)
      drhody = dblarr(m)
      if noff gt 0 then begin
        drhodx[off] = x[off] / rho[off]
        drhody[off] = y[off] / rho[off]
      endif
    endelse
  endelse
  dex = exp(x / 7d0)
  d = d0 + deltady * (y / 20d0) ^ 2 + deltadx * dex
  dddy = deltady * y * 0.005d0
  dddx = deltadx / 7d0 * dex
  dzeta = sqrt(z ^ 2 + d ^ 2)
  ddzetadx = d * dddx / dzeta
  ddzetady = d * dddy / dzeta
  ddzetadz = z / dzeta
  if m eq 1 then begin
    f = rows.f & b = rows.b & c = rows.c
    xk = x[0] & yk = y[0]
  endif else begin
    ; Expand the per-element values and the basis constants to [m, 5].
    if m eq 2 then begin
      f = rows.f2 & b = rows.b2 & c = rows.c2
      i = rows.i2
      rho = rho[i] & dzeta = dzeta[i]
      drhodx = drhodx[i] & drhody = drhody[i]
      ddzetadx = ddzetadx[i] & ddzetady = ddzetady[i] & ddzetadz = ddzetadz[i]
      xk = x[i] & yk = y[i]
    endif else begin
      f = rebin(rows.f, m, 5) & b = rebin(rows.b, m, 5) & c = rebin(rows.c, m, 5)
      rho = rebin(rho, m, 5) & dzeta = rebin(dzeta, m, 5)
      drhodx = rebin(drhodx, m, 5) & drhody = rebin(drhody, m, 5)
      ddzetadx = rebin(ddzetadx, m, 5) & ddzetady = rebin(ddzetady, m, 5)
      ddzetadz = rebin(ddzetadz, m, 5)
      xk = rebin(x, m, 5) & yk = rebin(y, m, 5)
    endelse
  endelse
  ; Evaluate all five fitted basis functions together.
  rpb = rho + b
  rmb = rho - b
  dzc = dzeta + c
  dzc2 = dzc ^ 2
  s1 = sqrt(rpb ^ 2 + dzc2)
  s2 = sqrt(rmb ^ 2 + dzc2)
  ds1drho = rpb / s1
  ds2drho = rmb / s2
  ds1ddz = dzc / s1
  ds2ddz = dzc / s2
  ds1dx = ds1drho * drhodx + ds1ddz * ddzetadx
  ds1dy = ds1drho * drhody + ds1ddz * ddzetady
  ds1dz = ds1ddz * ddzetadz
  ds2dx = ds2drho * drhodx + ds2ddz * ddzetadx
  ds2dy = ds2drho * drhody + ds2ddz * ddzetady
  ds2dz = ds2ddz * ddzetadz
  s1ts2 = s1 * s2
  s1ps2 = s1 + s2
  s1ps2sq = s1ps2 ^ 2
  fac1 = sqrt(s1ps2sq - (2d0 * b) ^ 2)
  asas = fac1 / (s1ts2 * s1ps2sq)
  asps = asas / s1ps2
  dasds1 = (1d0 / (fac1 * s2) - asps * (s2 * s2 + s1 * (3d0 * s1 + 4d0 * s2))) / (s1 * $
    s1ps2)
  dasds2 = (1d0 / (fac1 * s1) - asps * (s1 * s1 + s2 * (3d0 * s2 + 4d0 * s1))) / (s2 * $
    s1ps2)
  dasdx = dasds1 * ds1dx + dasds2 * ds2dx
  dasdy = dasds1 * ds1dy + dasds2 * ds2dy
  dasdz = dasds1 * ds1dz + dasds2 * ds2dz
  ; Sum the five basis functions of each element in order.
  if m eq 1 then begin
    sumz = total(f * dasdz, /double)
    sum3 = total(f * (2d0 * asas + xk * dasdx + yk * dasdy), /double)
  endif else begin
    sumz = total(f * dasdz, 2, /double)
    sum3 = total(f * (2d0 * asas + xk * dasdx + yk * dasdy), 2, /double)
  endelse
  dbx = -x * sumz
  dby = -y * sumz
  dbz = sum3
end

;+
; Procedure:
;     spd_geopack_t01_shlcar5x5
;
; Purpose:
;     Cartesian shielding harmonics (5x5 in Y and Z) of the tail modes
;     (SHLCAR5X5 of T01_01, called with tables A1 and A2). WHICH selects
;     mode 1 (1), mode 2 (2) or both (0). Both tables are evaluated together
;     as one [n, 50] array (columns 0-24 mode 1, 25-49 mode 2); the 25
;     harmonics of each mode are added in order by TOTAL.
;
;     dshift1, dshift2: the X shifts of the two modes (scalars or one value
;     per point). Outputs dh*1, dh*2 are scalars for one point or
;     n-element arrays.
;-

pro spd_geopack_t01_shlcar5x5, which, x, y, z, dshift1, dshift2, dhx1, dhy1, dhz1, dhx2, dhy2, dhz2
  compile_opt idl2
  common spd_geopack_t01_unwarped_tables, table_a1, table_a2, rows

  if n_elements(table_a1) eq 0 || n_elements(table_a2) eq 0 then begin
    a1 = spd_geopack_model_coeff('t01_unwarped_a1', 60, /zero_based)
    a2 = spd_geopack_model_coeff('t01_unwarped_a2', 60, /zero_based)
    ; Mode constants as [1, 50] rows (fit amplitudes are stored as
    ; (constant, shift) pairs for each (Y, Z) harmonic).
    mode = lindgen(25)
    iy = mode / 5L
    iz = mode mod 5L
    ky1 = 1d0 / a1[50 + iy] & kz1 = 1d0 / a1[55 + iz]
    ky2 = 1d0 / a2[50 + iy] & kz2 = 1d0 / a2[55 + iz]
    ky = [ky1, ky2] & kz = [kz1, kz2]
    rows = {ky: reform(ky, 1, 50), kz: reform(kz, 1, 50), kx: reform(sqrt(ky ^ 2 + kz ^ 2), 1, 50), $
      c0: reform([a1[2 * mode], a2[2 * mode]], 1, 50), c1: reform([a1[2 * mode + 1], a2[2 * mode + 1]], 1, 50)}
    table_a1 = a1
    table_a2 = a2
  endif
  n = n_elements(x)
  if which eq 0 then begin
    nm = 2
    if n eq 1 then begin
      shift = reform([replicate(dshift1[0], 25), replicate(dshift2[0], 25)], 1, 50)
      spd_geopack_t01_shl5_eval, rows, n, nm, x[0], y[0], z[0], shift, tx, ty, tz
    endif else begin
      shift = dblarr(n, 50)
      shift[*, 0:24] = (n_elements(dshift1) gt 1) ? rebin(dshift1, n, 25) : dshift1
      shift[*, 25:49] = (n_elements(dshift2) gt 1) ? rebin(dshift2, n, 25) : dshift2
    endelse
  endif else begin
    nm = 1
    shift = (which eq 1) ? dshift1 : dshift2
    if n eq 1 then shift = shift[0]
  endelse
  if n gt 1 or which ne 0 then begin
    ; Constants of the selected columns, expanded to [n, 25 * nm].
    cols = (which eq 0) ? lindgen(50) : lindgen(25) + 25L * (which - 1)
    k = 25L * nm
    q = {ky: rebin(rows.ky[0, cols], n, k), kz: rebin(rows.kz[0, cols], n, k), $
      kx: rebin(rows.kx[0, cols], n, k), c0: rebin(rows.c0[0, cols], n, k), c1: rebin(rows.c1[0, cols], n, k)}
    if n gt 1 then begin
      if n_elements(shift) gt 1 and which ne 0 then shift = rebin(shift, n, k)
      spd_geopack_t01_shl5_eval, q, n, nm, rebin(x, n, k), rebin(y, n, k), rebin(z, n, k), shift, $
        tx, ty, tz
    endif else spd_geopack_t01_shl5_eval, q, n, nm, x[0], y[0], z[0], shift, tx, ty, tz
  endif
  if n eq 1 then begin
    if which ne 2 then begin
      dhx1 = -tx[0] & dhy1 = ty[0] & dhz1 = -tz[0]
    endif
    if which eq 0 then begin
      dhx2 = -tx[1] & dhy2 = ty[1] & dhz2 = -tz[1]
    endif
    if which eq 2 then begin
      dhx2 = -tx[0] & dhy2 = ty[0] & dhz2 = -tz[0]
    endif
  endif else begin
    if which ne 2 then begin
      dhx1 = -tx[*, 0] & dhy1 = ty[*, 0] & dhz1 = -tz[*, 0]
    endif
    if which eq 0 then begin
      dhx2 = -tx[*, 1] & dhy2 = ty[*, 1] & dhz2 = -tz[*, 1]
    endif
    if which eq 2 then begin
      dhx2 = -tx[*, 0] & dhy2 = ty[*, 0] & dhz2 = -tz[*, 0]
    endif
  endelse
end

;+
; Procedure:
;     spd_geopack_t01_shl5_eval
;
; Purpose:
;     Harmonic sums of spd_geopack_t01_shlcar5x5 for NM modes. Q holds the
;     mode constants ky, kz, kx, c0, c1 with the shape of the per-point
;     arrays (passed by reference, fields used directly). Returns the
;     25-harmonic sums [n, NM] (without the sign of the x and z
;     components).
;-

pro spd_geopack_t01_shl5_eval, q, n, nm, xx, yy, zz, shift, tx, ty, tz
  compile_opt idl2

  amplitude = (q.c0 + shift * q.c1) * exp(xx * q.kx)
  yk = yy * q.ky
  zk = zz * q.kz
  cy = cos(yk)
  sz = sin(zk)
  tx = amplitude * q.kx * cy * sz
  ty = amplitude * q.ky * sin(yk) * sz
  tz = amplitude * q.kz * cy * cos(zk)
  ; Sum the 25 harmonics of each mode in order: [n, 25, nm] -> [n, nm].
  tx = total(reform(tx, n, 25, nm), 2, /double)
  ty = total(reform(ty, n, 25, nm), 2, /double)
  tz = total(reform(tz, n, 25, nm), 2, /double)
end

;+
; Procedure:
;     spd_geopack_t01_unwarped
;
; Purpose:
;     Combine the two shielded tail modes in the unwarped frame: each mode
;     is a tail current disk (scaled by ALPHA and shifted in X) plus its
;     5x5 Cartesian shielding field.
;-

pro spd_geopack_t01_unwarped, iopt, dxshift1, dxshift2, d, deltady, x, y, z, bx1, by1, bz1, $
  bx2, by2, bz2
  compile_opt idl2

  deltadx1 = 1d0
  alpha1 = 1.1d0
  xshift1 = 6d0
  deltadx2 = 0d0
  alpha2 = 0.25d0
  xshift2 = 4d0
  xm1 = -12d0
  xm2 = -12d0
  bx1 = 0d0
  by1 = 0d0
  bz1 = 0d0
  bx2 = 0d0
  by2 = 0d0
  bz2 = 0d0
  ; The shielding fields of the selected modes are evaluated together.
  if iopt lt 2d0 and iopt ne 1d0 then which = 0 else if iopt lt 2d0 then which = 1 $
  else if iopt ne 1d0 then which = 2 else which = -1
  if which ge 0 then $
    spd_geopack_t01_shlcar5x5, which, x, y, z, dxshift1, dxshift2, hx1, hy1, hz1, hx2, hy2, hz2
  ; Tail disk of each mode in its scaled and shifted frame.
  do1 = iopt lt 2d0
  do2 = iopt ne 1d0
  if do1 then begin
    xsc1 = (x - xshift1 - dxshift1) * alpha1 - xm1 * (alpha1 - 1d0)
    ysc1 = y * alpha1
    zsc1 = z * alpha1
    d0sc1 = d * alpha1
  endif
  if do2 then begin
    xsc2 = (x - xshift2 - dxshift2) * alpha2 - xm2 * (alpha2 - 1d0)
    ysc2 = y * alpha2
    zsc2 = z * alpha2
    d0sc2 = d * alpha2
  endif
  if do1 and do2 then begin
    ; Both disks in one call (elements: mode 1 points, then mode 2 points).
    n = n_elements(x)
    if n eq 1 then begin
      spd_geopack_t01_taildisk_01, [d0sc1, d0sc2], [deltadx1, deltadx2], deltady, [xsc1, xsc2], $
        [ysc1, ysc2], [zsc1, zsc2], fx, fy, fz
      fx1 = fx[0] & fy1 = fy[0] & fz1 = fz[0]
      fx2 = fx[1] & fy2 = fy[1] & fz2 = fz[1]
    endif else begin
      one = replicate(1d0, n)
      dy2 = (n_elements(deltady) gt 1) ? [deltady, deltady] : deltady
      spd_geopack_t01_taildisk_01, [d0sc1 * one, d0sc2 * one], [deltadx1 * one, deltadx2 * one], $
        dy2, [xsc1, xsc2], [ysc1, ysc2], [zsc1, zsc2], fx, fy, fz
      fx1 = fx[0:n - 1] & fy1 = fy[0:n - 1] & fz1 = fz[0:n - 1]
      fx2 = fx[n:*] & fy2 = fy[n:*] & fz2 = fz[n:*]
    endelse
  endif else if do1 then begin
    spd_geopack_t01_taildisk_01, d0sc1, deltadx1, deltady, xsc1, ysc1, zsc1, fx1, fy1, fz1
  endif else if do2 then begin
    spd_geopack_t01_taildisk_01, d0sc2, deltadx2, deltady, xsc2, ysc2, zsc2, fx2, fy2, fz2
  endif
  if do1 then begin
    bx1 = fx1 + hx1
    by1 = fy1 + hy1
    bz1 = fz1 + hz1
  endif
  if do2 then begin
    bx2 = fx2 + hx2
    by2 = fy2 + hy2
    bz2 = fz2 + hz2
  endif
end

;+
; Procedure:
;     spd_geopack_t01_warped
;
; Purpose:
;     Apply the azimuthal tail warp (rotation about the GSM X axis by an
;     angle growing with the tilt and with rho) and transform the field of
;     the unwarped tail with the Jacobian of that mapping.
;-

pro spd_geopack_t01_warped, iopt, g, dxshift1, dxshift2, d, deltady, ps, x, y, z, bx1, by1, $
  bz1, bx2, by2, bz2
  compile_opt idl2

  dgdx = 0d0
  xl = 20d0
  dxldx = 0d0
  sps = sin(ps)
  n = n_elements(x)
  ; Warp the tail in cylindrical coordinates about the GSM X axis.
  rho2 = y ^ 2 + z ^ 2
  rho = sqrt(rho2)
  ; On the X axis the azimuth is undefined; use phi = 0 there.
  if n eq 1 then begin
    if y eq 0d0 and z eq 0d0 then begin
      phi = 0d0
      cphi = 1d0
      sphi = 0d0
    endif else begin
      phi = atan(z, y)
      cphi = y / rho
      sphi = z / rho
    endelse
  endif else begin
    on_axis = where(y eq 0d0 and z eq 0d0, n_axis, complement = off, ncomplement = n_off)
    if n_axis eq 0 then begin
      phi = atan(z, y)
      cphi = y / rho
      sphi = z / rho
    endif else begin
      phi = dblarr(n)
      cphi = replicate(1d0, n)
      sphi = dblarr(n)
      if n_off gt 0 then begin
        phi[off] = atan(z[off], y[off])
        cphi[off] = y[off] / rho[off]
        sphi[off] = z[off] / rho[off]
      endif
    endelse
  endelse
  rr4l4 = rho / (rho2 ^ 2 + xl ^ 4)
  f = phi + g * rho2 * rr4l4 * cphi * sps
  dfdphi = 1d0 - g * rho2 * rr4l4 * sphi * sps
  dfdrho = g * rr4l4 ^ 2 * (3d0 * xl ^ 4 - rho2 ^ 2) * cphi * sps
  dfdx = rr4l4 * cphi * sps * (dgdx * rho2 - g * rho * rr4l4 * 4d0 * xl ^ 3 * dxldx)
  cf = cos(f)
  sf = sin(f)
  yas = rho * cf
  zas = rho * sf
  spd_geopack_t01_unwarped, iopt, dxshift1, dxshift2, d, deltady, x, yas, zas, bx_as1, by_as1, $
    bz_as1, bx_as2, by_as2, bz_as2
  brho_as = by_as1 * cf + bz_as1 * sf
  bphi_as = -by_as1 * sf + bz_as1 * cf
  brho_s = brho_as * dfdphi
  bphi_s = bphi_as - rho * (bx_as1 * dfdx + brho_as * dfdrho)
  bx1 = bx_as1 * dfdphi
  by1 = brho_s * cphi - bphi_s * sphi
  bz1 = brho_s * sphi + bphi_s * cphi
  brho_as = by_as2 * cf + bz_as2 * sf
  bphi_as = -by_as2 * sf + bz_as2 * cf
  brho_s = brho_as * dfdphi
  bphi_s = bphi_as - rho * (bx_as2 * dfdx + brho_as * dfdrho)
  bx2 = bx_as2 * dfdphi
  by2 = brho_s * cphi - bphi_s * sphi
  bz2 = brho_s * sphi + bphi_s * cphi
end


;+
; Procedure:
;     spd_geopack_t01_deformed
;
; Purpose:
;     Tail current field of T01 with the tilt-dependent bending and warping
;     of the current sheet (DEFORMED, WARPED, UNWARPED, TAILDISK of T01_01),
;     shared by T01, T01_S and TS04.
;
; Calling Sequence:
;     spd_geopack_t01_deformed, iopt, ps, x, y, z, rh0, g, dxshift1, dxshift2, d0, $
;       deltady, bx1, by1, bz1, bx2, by2, bz2
;
; Inputs:
;     iopt: Tail mode selector (0 both, 1 mode 1 only, 2 mode 2 only).
;     ps: Dipole tilt (radians), scalar or one value per point.
;     x, y, z: Position(s) (scaled GSM); scalars or n-element arrays.
;     rh0, g: Hinging distance and warping amplitude (scalars).
;     dxshift1, dxshift2: X shifts of the two tail modes (scalars or one
;         value per point).
;     d0, deltady: Current sheet half-thickness and its Y increase (scalars
;         or one value per point).
;
; Outputs:
;     bx1, by1, bz1, bx2, by2, bz2: Fields of tail modes 1 and 2 (unselected
;         modes are 0), scalars for one point or n-element arrays.
;
; Notes:
;     This version evaluates many points at once. The former GEOMETRY
;     structure is replaced by explicit arguments, so that the parameters
;     can differ from point to point. The per-point formulas are those of
;     the original scalar code, so results are bitwise identical to it.
;
; License:
;     IDL port of the T01 module of the Python geopack package of Sheng Tian
;     (MIT License, Copyright (c) 2018 Sheng Tian; full notice in
;     spd_geopack_t01_field.pro).
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_t01_deformed.pro $
;-

pro spd_geopack_t01_deformed, iopt, ps, x, y, z, rh0, g, dxshift1, dxshift2, d0, deltady, $
  bx1, by1, bz1, bx2, by2, bz2
  compile_opt idl2

  rh2 = -5.2d0
  ieps = 3d0
  sps = sin(ps)
  r2 = x ^ 2 + y ^ 2 + z ^ 2
  r = sqrt(r2)
  zr = z / r
  rh = rh0 + rh2 * zr ^ 2
  drhdr = -zr / r * 2d0 * rh2 * zr
  drhdz = 2d0 * rh2 * zr / r
  ; Radial bending rotates the tail and changes the field through its Jacobian.
  rrh = r / rh
  f = 1d0 / (1d0 + rrh ^ ieps) ^ (1d0 / ieps)
  dfdr = -rrh ^ (ieps - 1d0) * f ^ (ieps + 1d0) / rh
  dfdrh = -rrh * dfdr
  spsas = sps * f
  cpsas = sqrt(1d0 - spsas ^ 2)
  xas = x * cpsas - z * spsas
  zas = x * spsas + z * cpsas
  facps = sps / cpsas * (dfdr + dfdrh * drhdr) / r
  psasx = facps * x
  psasy = facps * y
  psasz = facps * z + sps / cpsas * dfdrh * drhdz
  dxasdx = cpsas - zas * psasx
  dxasdy = -zas * psasy
  dxasdz = -spsas - zas * psasz
  dzasdx = spsas + xas * psasx
  dzasdy = xas * psasy
  dzasdz = cpsas + xas * psasz
  fac1 = dxasdz * dzasdy - dxasdy * dzasdz
  fac2 = dxasdx * dzasdz - dxasdz * dzasdx
  fac3 = dzasdx * dxasdy - dxasdx * dzasdy
  spd_geopack_t01_warped, iopt, g, dxshift1, dxshift2, d0, deltady, ps, xas, y, zas, bxas1, byas1, $
    bzas1, bxas2, byas2, bzas2
  bx1 = bxas1 * dzasdz - bzas1 * dxasdz + byas1 * fac1
  by1 = byas1 * fac2
  bz1 = bzas1 * dxasdx - bxas1 * dzasdx + byas1 * fac3
  bx2 = bxas2 * dzasdz - bzas2 * dxasdz + byas2 * fac1
  by2 = byas2 * fac2
  bz2 = bzas2 * dxasdx - bxas2 * dzasdx + byas2 * fac3
end
