;+
; Procedure:
;     spd_geopack_t01_shlcar3x3_01
;
; Purpose:
;     Magnetopause shielding field of the Earth's dipole (SHLCAR3X3 of
;     T01_01), shared by T01, T01_S and TS04.
;
; Calling Sequence:
;     spd_geopack_t01_shlcar3x3_01, x, y, z, ps, bx, by, bz
;
; Inputs:
;     x, y, z: Position(s) (scaled GSM); scalars or n-element arrays.
;     ps: Dipole tilt (radians), a scalar or one value per point.
;
; Outputs:
;     bx, by, bz: Shielding field, scalars for one point or n-element arrays.
;
; Notes:
;     The field is the sum of two families of 3x3 Cartesian harmonics in
;     coordinates rotated by a[48]*PS and a[49]*PS. All points and the 18
;     harmonics of both families are evaluated as one [n, 18] array (family
;     0 in columns 0-8, family 1 in 9-17); the families differ only in
;     which of sin/cos(z) enters each component, in the sign of the Z
;     component and in the factor sin(ps) of the second family's amplitude,
;     applied column by column, and in the special form of every third
;     vertical harmonic of family 0, which overwrites those columns. The
;     nine harmonics of each family are then added in their original order
;     by TOTAL along the mode dimension (sequential, like the scalar TOTAL
;     of the original code), and the field is 0 + family 0 + family 1, so
;     the result is bitwise identical to the original point-by-point code.
;     The mode constants derived from the table are computed once, when the
;     table is loaded, with the same operations as before, and kept in a
;     pointer array (dereferences are as fast as local variables).
;
; License:
;     IDL port of the T01 module of the Python geopack package of Sheng Tian
;     (MIT License, Copyright (c) 2018 Sheng Tian; full notice in
;     spd_geopack_t01_field.pro).
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_t01_shlcar3x3_01.pro $
;-

;+
; Procedure:
;     spd_geopack_t01_shl3_eval
;
; Purpose:
;     Harmonic sums of spd_geopack_t01_shlcar3x3_01. M is the pointer array
;     of mode constants (rows: 0 ky, 1 kz, 2 kz with the sign of the Z
;     component, 3 kx, 4 -kx, 5 c0, 6 c1, 7 rotation factor; 8-12 for the
;     special columns 2, 5, 8: kx, ky, kz, 1/kx, kz^2) with the shape of the
;     per-point arrays. Returns T [n, 6]: the nine-mode sums for (component,
;     family).
;-

pro spd_geopack_t01_shl3_eval, m, n, xx, yy, zz, tilt, t
  compile_opt idl2

  cps = cos(tilt)
  sps = sin(tilt)
  ; Rotation of each family's frame.
  angle = tilt * *m[7]
  ca = cos(angle)
  sa = sin(angle)
  rx = xx * ca - zz * sa
  rz = xx * sa + zz * ca
  yk = yy * *m[0]
  cy = cos(yk)
  sy = sin(yk)
  zk = rz * *m[1]
  cz = cos(zk)
  sz = sin(zk)
  amp = exp(rx * *m[3]) * (*m[5] + *m[6] * cps)
  ; The second family is odd in the tilt.
  amp[*, 9:*] *= (n_elements(sps) gt 1) ? sps[*, 9:*] : sps
  ; Family 0: fx = -kx cy sz, fy = ky sy sz, fz = -kz cy cz;
  ; family 1: fx = -kx cy cz, fy = ky sy cz, fz = kz cy sz.
  s1 = [[sz[*, 0:8]], [cz[*, 9:*]]]
  s2 = [[cz[*, 0:8]], [sz[*, 9:*]]]
  fx = *m[4] * cy * s1
  fy = *m[0] * sy * s1
  fz = *m[2] * cy * s2
  ; Each third vertical harmonic of family 0 is the dipole derivative of
  ; its potential.
  k = [2L, 5L, 8L]
  cyk = cy[*, k] & syk = sy[*, k] & czk = cz[*, k] & szk = sz[*, k]
  rxk = rx[*, k] & rzk = rz[*, k]
  fx[*, k] = -cyk * (*m[8] * rzk * czk + szk * *m[10] * (rxk + *m[11]))
  fy[*, k] = *m[9] * syk * (rzk * czk + rxk * *m[10] * szk / *m[8])
  fz[*, k] = -cyk * (czk * (1d0 + rxk * *m[12] / *m[8]) - rzk * *m[10] * szk)
  ; Add the nine harmonics of each (component, family) in order.
  t = total(reform([[amp * (fx * ca + fz * sa)], [amp * fy], [amp * (fz * ca - fx * sa)]], n, 9, 6), $
    2, /double)
end

pro spd_geopack_t01_shlcar3x3_01, x, y, z, ps, bx, by, bz
  compile_opt idl2
  common spd_geopack_t01_shlcar3x3_01_tables, table_a, modes

  if n_elements(table_a) eq 0 || n_elements(modes) eq 0 then begin
    a = spd_geopack_model_coeff('t01_shlcar3x3_01_a', 50, /zero_based)
    ; Mode constants as [1, 18] rows (family 0 then family 1; the vertical
    ; index varies fastest): wave numbers ky, kz, kx = sqrt(ky^2 + kz^2),
    ; the amplitude coefficients a[j] and a[j+1]*(family+1), the rotation
    ; factor a[48+family].
    mode = lindgen(9)
    ky = dblarr(18) & kz = ky & kx = ky & c0 = ky & c1 = ky & af = ky
    for family = 0, 1 do begin
      cols = 9 * family + mode
      ky[cols] = 1d0 / a[36 + 6 * family + mode / 3L]
      kz[cols] = 1d0 / a[39 + 6 * family + mode mod 3L]
      kx[cols] = sqrt(ky[cols] ^ 2 + kz[cols] ^ 2)
      j = 18L * family + 2L * mode
      c0[cols] = a[j]
      c1[cols] = a[j + 1] * (family + 1)
      af[cols] = a[48 + family]
    endfor
    kzs = [-kz[0:8], kz[9:*]]
    ; Columns 2, 5, 8: every third vertical harmonic of family 0.
    k = [2L, 5L, 8L]
    rows = list(ky, kz, kzs, kx, -kx, c0, c1, af, kx[k], ky[k], kz[k], 1d0 / kx[k], kz[k] ^ 2)
    m = ptrarr(13)
    foreach row, rows, i do m[i] = ptr_new(reform(row, 1, n_elements(row)))
    modes = m
    table_a = a
  endif

  n = n_elements(x)
  if n eq 1 then begin
    ; One point: scalars broadcast over the [1, 18] mode rows.
    spd_geopack_t01_shl3_eval, modes, 1, x[0], y[0], z[0], ps[0], t
  endif else begin
    ; n points: expand the rows and the per-point values to [n, 18]
    ; (IDL does not broadcast [n] against [n, 18]).
    q = ptrarr(13)
    for i = 0, 12 do q[i] = ptr_new(rebin(*modes[i], n, n_elements(*modes[i])))
    tilt = (n_elements(ps) gt 1) ? rebin(ps, n, 18) : ps[0]
    spd_geopack_t01_shl3_eval, q, n, rebin(x, n, 18), rebin(y, n, 18), rebin(z, n, 18), tilt, t
    ptr_free, q
  endelse
  ; Each component: 0 + family 0 + family 1, as "field += [...]" did.
  if n eq 1 then begin
    bx = 0d0 + t[0, 0] + t[0, 1]
    by = 0d0 + t[0, 2] + t[0, 3]
    bz = 0d0 + t[0, 4] + t[0, 5]
  endif else begin
    bx = 0d0 + t[*, 0] + t[*, 1]
    by = 0d0 + t[*, 2] + t[*, 3]
    bz = 0d0 + t[*, 4] + t[*, 5]
  endelse
end
