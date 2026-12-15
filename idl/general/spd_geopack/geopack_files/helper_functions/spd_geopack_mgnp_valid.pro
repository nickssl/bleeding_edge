;+
; Function:
;     spd_geopack_mgnp_valid
;
; Purpose:
;     Convert density and speed to pressure in the caller's local PRESSURE
;     vector and return the indices usable by the T96 and Shue magnetopauses.
;     Inputs are double vectors of equal length. BZ is needed only by Shue.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_mgnp_valid.pro $
;-
function spd_geopack_mgnp_valid, x, y, z, pressure, speed, n_valid, bz=bz
  compile_opt idl2
  ; For one point scalar FINITE is both faster and safe on NaNs.
  if n_elements(x) eq 1 then begin
    n_valid = 0L
    if ~finite(x[0]) || ~finite(y[0]) || ~finite(z[0]) || $
        ~finite(pressure[0]) || ~finite(speed[0]) then return, -1L
    if n_elements(bz) gt 0 && ~finite(bz[0]) then return, -1L
    if speed[0] ge 0d0 then pressure[0] *= 1.94d-6*speed[0]^2d0
    if ~finite(pressure[0]) || pressure[0] le 0d0 then return, -1L
    n_valid = 1L
    return, 0L
  endif

  valid = spd_geopack_finite_double(x) and spd_geopack_finite_double(y) and $
    spd_geopack_finite_double(z) and spd_geopack_finite_double(pressure) and $
    spd_geopack_finite_double(speed)
  if n_elements(bz) gt 0 then valid and= spd_geopack_finite_double(bz)
  rows = where(valid, n_valid)
  if n_valid eq 0 then return, rows

  density = where(speed[rows] ge 0d0, n_density)
  if n_density gt 0 then begin
    density = rows[density]
    pressure[density] *= 1.94d-6*speed[density]^2d0
  endif
  ; A computed pressure may also be nonfinite. Clear those values before
  ; the positivity test to avoid comparing NaNs.
  bad = where(~spd_geopack_finite_double(pressure), n_bad)
  if n_bad gt 0 then pressure[bad] = 0d0
  return, where(valid and (pressure gt 0d0), n_valid)
end
