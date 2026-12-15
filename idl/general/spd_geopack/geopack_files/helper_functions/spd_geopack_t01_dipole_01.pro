;+
; Procedure:
;     spd_geopack_t01_blend
;
; Purpose:
;     In the magnetopause boundary layer (s0 - dsig <= sigma < s0 + dsig)
;     replace the internal field BX, BY, BZ of the selected points by its
;     blend with the IMF (OIMFX, OIMFY, OIMFZ), both taken with the dipole
;     field added. Shared by T01 and TS04.
;-

pro spd_geopack_t01_blend, sigma, s0, dsig, ps, x, y, z, oimfx, oimfy, oimfz, bx, by, bz
  compile_opt idl2

  n = n_elements(sigma)
  if n eq 1 then begin
    if sigma lt s0 - dsig then return
    fint = 0.5d0 * (1d0 - (sigma - s0) / dsig)
    fext = 0.5d0 * (1d0 + (sigma - s0) / dsig)
    spd_geopack_t01_dipole_01, ps, x, y, z, qx, qy, qz
    bx = (bx + qx) * fint + oimfx * fext - qx
    by = (by + qy) * fint + oimfy * fext - qy
    bz = (bz + qz) * fint + oimfz * fext - qz
    return
  endif
  lay = where(~(sigma lt s0 - dsig), nlay)
  if nlay eq 0 then return
  sl = sigma[lay]
  fint = 0.5d0 * (1d0 - (sl - s0) / dsig)
  fext = 0.5d0 * (1d0 + (sl - s0) / dsig)
  psl = (n_elements(ps) gt 1) ? ps[lay] : ps
  spd_geopack_t01_dipole_01, psl, x[lay], y[lay], z[lay], qx, qy, qz
  oy = (n_elements(oimfy) gt 1) ? oimfy[lay] : oimfy
  oz = (n_elements(oimfz) gt 1) ? oimfz[lay] : oimfz
  ; The internal fields may still be scalars (e.g. all systems switched off).
  if n_elements(bx) eq 1 then bx = replicate(bx, n)
  if n_elements(by) eq 1 then by = replicate(by, n)
  if n_elements(bz) eq 1 then bz = replicate(bz, n)
  bx[lay] = (bx[lay] + qx) * fint + oimfx * fext - qx
  by[lay] = (by[lay] + qy) * fint + oy * fext - qy
  bz[lay] = (bz[lay] + qz) * fint + oz * fext - qz
end

;+
; Procedure:
;     spd_geopack_t01_unwarp_iter
;
; Purpose:
;     Iteratively remove the tilt-dependent bending of the tail (hinging
;     distance RH0 + RH2 * (z/r)^2) to find the unwarped coordinates XSS,
;     ZSS used for the magnetopause distance. Each point iterates until its
;     own change is <= 1e-6; points that have converged are no longer
;     updated. Shared by T01 and TS04.
;-

pro spd_geopack_t01_unwarp_iter, rh0, rh2, sps, x, z, r, xss, zss
  compile_opt idl2

  n = n_elements(x)
  if n eq 1 then begin
    xss = x
    zss = z
    dd = 1d0
    while dd gt 1d-06 do begin
      xsold = xss
      zsold = zss
      rh = rh0 + rh2 * (zss / r) ^ 2
      sinpsas = sps / (1d0 + (r / rh) ^ 3) ^ 0.33333333d0
      cospsas = sqrt(1d0 - sinpsas ^ 2)
      zss = x * sinpsas + z * cospsas
      xss = x * cospsas - z * sinpsas
      dd = abs(xss - xsold) + abs(zss - zsold)
    endwhile
    return
  endif
  xss = x
  zss = z
  idx = lindgen(n)
  xa = x
  za = z
  ra = r
  sa = sps
  xsa = x
  zsa = z
  while 1 do begin
    rh = rh0 + rh2 * (zsa / ra) ^ 2
    sinpsas = sa / (1d0 + (ra / rh) ^ 3) ^ 0.33333333d0
    cospsas = sqrt(1d0 - sinpsas ^ 2)
    zn = xa * sinpsas + za * cospsas
    xn = xa * cospsas - za * sinpsas
    dd = abs(xn - xsa) + abs(zn - zsa)
    xss[idx] = xn
    zss[idx] = zn
    keep = where(dd gt 1d-06, nkeep)
    if nkeep eq 0 then break
    if nkeep lt n_elements(idx) then begin
      idx = idx[keep]
      xa = xa[keep]
      za = za[keep]
      ra = ra[keep]
      if n_elements(sa) gt 1 then sa = sa[keep]
      xsa = xn[keep]
      zsa = zn[keep]
    endif else begin
      xsa = xn
      zsa = zn
    endelse
  endwhile
end

;+
; Procedure:
;     spd_geopack_t01_dipole_01
;
; Purpose:
;     Earth's dipole field (moment 30115 nT RE^3) for the tilt PS, used in the
;     magnetopause transition layer of T01, T01_S and TS04. Works on scalars
;     or on arrays of points (element by element).
;
;     This file also holds two helpers shared by T01 and TS04
;     (spd_geopack_t01_blend, spd_geopack_t01_unwarp_iter); the field
;     routines compile it with RESOLVE_ROUTINE before their first use.
;
; License:
;     IDL port of the T01 module of the Python geopack package of Sheng Tian
;     (MIT License, Copyright (c) 2018 Sheng Tian; full notice in
;     spd_geopack_t01_field.pro).
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_t01_dipole_01.pro $
;-

pro spd_geopack_t01_dipole_01, ps, x, y, z, bx, by, bz
  compile_opt idl2

  q0 = 30115d0
  sps = sin(ps)
  cps = cos(ps)
  x2 = x ^ 2
  y2 = y ^ 2
  z2 = z ^ 2
  xz3 = 3d0 * x * z
  q = q0 / sqrt(x2 + y2 + z2) ^ 5
  bx = q * ((y2 + z2 - 2d0 * x2) * sps - xz3 * cps)
  by = -3d0 * y * q * (x * sps + z * cps)
  bz = q * ((x2 + y2 - 2d0 * z2) * cps - xz3 * sps)
end
