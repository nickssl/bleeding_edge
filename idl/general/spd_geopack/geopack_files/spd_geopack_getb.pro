;+
; Procedure:
;     spd_geopack_getb
;
; Purpose:
;     Boynton coupling index (B-index) used as a driver of TA15B.
;     Replacement for GEOPACK_GETB of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_getb, nsw, vsw, by, bz, bindex
;
; Inputs:
;     nsw: Solar wind proton density (cm^-3), five-minute samples.
;     vsw: Solar wind speed (km/s).
;     by, bz: IMF By and Bz (nT). All inputs have the same number of samples.
;
; Outputs:
;     bindex: Mean of (N/5)^0.5 (V/400)^2.5 (Bt/5) sin^6(theta/2) over the
;         current and six preceding samples, with Bt the transverse IMF and
;         theta its clock angle. The first six values are zero. A sample
;         with a nonfinite input, or a negative density or speed, is
;         missing: each full window that contains it gives NaN.
;
; Keywords:
;     help: Print the calling sequence and return.
;
; References:
;     Tsyganenko and Andreeva (2015), doi:10.1002/2015JA021641.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_getb.pro $
;-

pro spd_geopack_getb, nsw, vsw, by, bz, bindex, help=help
  compile_opt idl2
  if keyword_set(help) then begin
    print, 'spd_geopack_getb, nsw, vsw, by, bz, bindex'
    return
  endif
  n = spd_geopack_index_input(nsw, vsw, by, bz)
  density = reform(double(nsw), n)
  speed = reform(double(vsw), n)
  imf_y = reform(double(by), n)
  imf_z = reform(double(bz), n)
  ; As in GETG and GETW, a nonfinite input or a negative density or speed
  ; makes the sample missing (NaN), so it gives NaN in each full window that
  ; contains it instead of an infinite or NaN-producing power.
  coupling = replicate(!values.d_nan, n)
  usable = spd_geopack_finite_double(density, /nonnegative) and spd_geopack_finite_double(speed, /nonnegative) and $
    spd_geopack_finite_double(imf_y) and spd_geopack_finite_double(imf_z)
  good = where(usable, n_good)
  if n_good gt 0 then begin
    bt = sqrt(imf_y[good]^2d0 + imf_z[good]^2d0)
    clock = atan(imf_y[good], imf_z[good])
    halfsin2 = sin(clock / 2d0)^2d0
    coupling[good] = (density[good] / 5d0)^0.5d0 * (speed[good] / 400d0)^2.5d0 * $
      (bt / 5d0) * halfsin2^3d0
  endif
  bindex = spd_geopack_index_average(coupling, 7L, 0L)
end
