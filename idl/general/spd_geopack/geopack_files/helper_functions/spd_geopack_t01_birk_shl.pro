;+
; Function:
;     spd_geopack_t01_shl_prep
;
; Purpose:
;     Precompute the mode constants of one or more BIRK_SHL coefficient
;     tables (86 values each, the columns of TABLES) for
;     spd_geopack_t01_birk_shl. Each table gives two symmetry families of
;     nine Cartesian harmonics. The result holds [1, 18*T] rows whose
;     columns are ordered (mode, table, family): family 0 of all tables
;     first, then family 1. For family f, table t and mode j:
;       iy, iz: the wave numbers 1/a[72+6f+j/3] and 1/a[75+6f+j mod 3]
;       w:      the X decay rate sqrt(iy^2 + iz^2); wneg = -w
;       izs:    -iz for family 0, +iz for family 1 (sign of the Z component)
;       c0..c3: the amplitude coefficients a[i], a[i+1], a[i+2], a[i+3]
;               (i = 4*j + 36*f) of the X_SC and tilt dependence
;       af:     the tilt rotation factor a[84+f]
;       tfac:   1 for family 0, 2 for family 1 (tilt factor cos(ps) * tfac)
;     These are computed with the same operations as the original code
;     (negation and multiplication by 1 or 2 are exact), so the values are
;     bitwise identical to its intermediates.
;-

function spd_geopack_t01_shl_prep, tables
  compile_opt idl2

  ntab = n_elements(tables) / 86L
  mode = lindgen(9)
  k = 9L * ntab
  iy = dblarr(1, 2 * k) & iz = iy & w = iy & izs = iy & c0 = iy & c1 = iy & c2 = iy & c3 = iy
  af = iy & tfac = iy
  for family = 0, 1 do begin
    for t = 0L, ntab - 1 do begin
      a = tables[*, t]
      inv_y = 1d0 / a[72 + 6 * family + mode / 3L]
      inv_z = 1d0 / a[75 + 6 * family + mode mod 3L]
      cols = family * k + 9L * t + mode
      iy[cols] = inv_y
      iz[cols] = inv_z
      izs[cols] = (family eq 0) ? -inv_z : inv_z
      w[cols] = sqrt(inv_y ^ 2 + inv_z ^ 2)
      j = 4L * mode + family * 36L
      c0[cols] = a[j]
      c1[cols] = a[j + 1]
      c2[cols] = a[j + 2]
      c3[cols] = a[j + 3]
      af[cols] = a[84 + family]
      tfac[cols] = family + 1d0
    endfor
  endfor
  ; Pointer rows: 0 iy, 1 iz, 2 izs, 3 w, 4 wneg, 5 af, 6 tfac, 7-10 c0-c3
  ; (pointer dereferences are as fast as local variables in expressions).
  q = ptrarr(11)
  foreach row, list(iy, iz, izs, w, -w, af, tfac, c0, c1, c2, c3), i do q[i] = ptr_new(row)
  return, {q: q, ntab: ntab}
end

;+
; Procedure:
;     spd_geopack_t01_shl_eval
;
; Purpose:
;     Harmonic sums of spd_geopack_t01_birk_shl. Q is the pointer array of
;     mode constants (order of spd_geopack_t01_shl_prep) with the shape of
;     the per-point arrays. Returns T, [n, 6*ntab]: the nine-mode sums for
;     (component, family, table).
;-

pro spd_geopack_t01_shl_eval, q, n, ntab, xx, yy, zz, ps_k, xsc, tilt_cos, tilt_sin, t
  compile_opt idl2

  ; Rows of Q: 0 iy, 1 iz, 2 izs, 3 w, 4 wneg, 5 af, 6 tfac, 7-10 c0-c3.
  k = 9L * ntab
  ; Rotate X and Z by the table's tilt factor (af) times PS.
  angle = ps_k * *q[5]
  ca = cos(angle)
  sa = sin(angle)
  rx = xx * ca - zz * sa
  rz = xx * sa + zz * ca
  amplitude = exp(rx * *q[3])
  ; The second family's amplitude has the factor sin(ps) (odd in tilt).
  amplitude[*, k:*] *= tilt_sin
  yk = yy * *q[0]
  cy = cos(yk)
  sy = sin(yk)
  zk = rz * *q[1]
  cz = cos(zk)
  sz = sin(zk)
  ; Family 0: fx = -w cy sz, fy = iy sy sz, fz = -iz cy cz;
  ; family 1: fx = -w cy cz, fy = iy sy cz, fz = iz cy sz.
  s1 = [[sz[*, 0:k - 1]], [cz[*, k:*]]]
  s2 = [[cz[*, 0:k - 1]], [sz[*, k:*]]]
  fx = *q[4] * cy * s1
  fy = *q[0] * sy * s1
  fz = *q[2] * cy * s2
  ; Tilt factor cos(ps) (family 0) or 2 cos(ps) (family 1).
  tilt_factor = tilt_cos * *q[6]
  weight = amplitude * (*q[7] + *q[8] * xsc + (*q[9] + *q[10] * xsc) * tilt_factor)
  ; Sum the nine modes of each (component, family, table) in order.
  t = total(reform([[weight * (fx * ca + fz * sa)], [weight * fy], [weight * (fz * ca - fx * sa)]], $
    n, 9, 6 * ntab), 2, /double)
end

;+
; Procedure:
;     spd_geopack_t01_birk_shl
;
; Purpose:
;     Cartesian harmonic shielding field of one Birkeland or ring current
;     mode (BIRK_SHL of T01_01), shared by T01, T01_S and TS04.
;
;     This version evaluates several shielding tables at once (e.g. the
;     four Birkeland modes and the two ring currents) and many points at
;     once.
;
; Calling Sequence:
;     spd_geopack_t01_birk_shl, prep, ps, x_sc, x, y, z, bx, by, bz
;
; Inputs:
;     prep: Mode constants of T tables from spd_geopack_t01_shl_prep.
;     ps:   Dipole tilt (radians), scalar or one per point.
;     x_sc: Scale parameters X_SC: a T-element vector (one value per
;           table, shared by all points) or an [n, T] array (per point).
;     x, y, z: Position(s); scalars (one point) or n-element arrays.
;
; Outputs:
;     bx, by, bz: Shielding fields, [n, T] arrays (column t belongs to
;           table t; [1, T] for one point).
;
; Notes:
;     All 18 harmonics (two families of nine) of all tables and all points
;     are evaluated as one [n, 18*T] array, with the formulas of the
;     original routine: the two families differ only in which of
;     sin/cos(z) enters each component, in the sign of the Z component, in
;     the tilt factor (cos ps or 2 cos ps) and in the factor sin(ps) of the
;     second family's amplitude, which are applied column by column. For
;     each table and family the nine modes are added in order by TOTAL along
;     the mode dimension; the field is then 0 + family 0 + family 1, as the
;     original "field += [...]" did. Results are bitwise identical to
;     calling the original once per table and point.
;
; License:
;     IDL port of the T01 module of the Python geopack package of Sheng Tian
;     (MIT License, Copyright (c) 2018 Sheng Tian; full notice in
;     spd_geopack_t01_field.pro).
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_t01_birk_shl.pro $
;-

pro spd_geopack_t01_birk_shl, prep, ps, x_sc, x, y, z, bx, by, bz
  compile_opt idl2

  ntab = prep.ntab
  k = 9L * ntab
  k2 = 2L * k
  n = n_elements(x)
  tilt_cos = cos(ps)
  tilt_sin = sin(ps)
  ; X_SC of each table, repeated over its nine modes and both families.
  if n_elements(x_sc) eq ntab then xsc = reform(rebin(reform(x_sc, 1, 1, ntab), 1, 9, ntab, 2), 1, k2) $
  else xsc = reform(rebin(reform(x_sc, n, 1, ntab), n, 9, ntab, 2), n, k2)
  if n eq 1 then begin
    ; One point: scalars broadcast over the [1, K2] rows.
    spd_geopack_t01_shl_eval, prep.q, n, ntab, x[0], y[0], z[0], ps[0], xsc, tilt_cos[0], $
      tilt_sin[0], t
  endif else begin
    ; n points: expand everything to [n, K2] (IDL does not broadcast).
    q = ptrarr(11)
    for i = 0, 10 do q[i] = ptr_new(rebin(*prep.q[i], n, k2))
    if n_elements(xsc) eq k2 then xsc = rebin(xsc, n, k2)
    if n_elements(ps) gt 1 then begin
      ps_k = rebin(ps, n, k2)
      tilt_cos = rebin(tilt_cos, n, k2)
      tilt_sin = rebin(tilt_sin, n, k)
    endif else ps_k = ps[0]
    spd_geopack_t01_shl_eval, q, n, ntab, rebin(x, n, k2), rebin(y, n, k2), rebin(z, n, k2), ps_k, $
      xsc, tilt_cos, tilt_sin, t
    ptr_free, q
  endelse
  ; T[*, c*2T + f*T + t]: component c, family f, table t. Each table:
  ; 0 + family 0 + family 1.
  t0 = 0d0 + t[*, 0:ntab - 1]
  bx = t0 + t[*, ntab:2 * ntab - 1]
  t0 = 0d0 + t[*, 2 * ntab:3 * ntab - 1]
  by = t0 + t[*, 3 * ntab:4 * ntab - 1]
  t0 = 0d0 + t[*, 4 * ntab:5 * ntab - 1]
  bz = t0 + t[*, 5 * ntab:*]
end
