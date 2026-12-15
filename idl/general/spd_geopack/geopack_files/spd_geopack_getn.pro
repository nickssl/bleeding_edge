;+
; Procedure:
;     spd_geopack_getn
;
; Purpose:
;     Newell coupling index (N-index) used as a driver of TA15N and TA16.
;     Replacement for GEOPACK_GETN of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_getn, vsw, by, bz, nindex
;
; Inputs:
;     vsw: Solar wind speed (km/s), five-minute samples.
;     by, bz: IMF By and Bz (nT). All inputs have the same number of samples.
;
; Outputs:
;     nindex: Mean of 0.86 (V/400)^(4/3) (Bt/5)^(2/3) sin^(8/3)(theta/2)
;         over the current and six preceding samples. The first six values
;         are zero. A sample with a nonfinite input or a negative speed is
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
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_getn.pro $
;-

pro spd_geopack_getn, vsw, by, bz, nindex, help=help
  compile_opt idl2
  if keyword_set(help) then begin
    print, 'spd_geopack_getn, vsw, by, bz, nindex'
    return
  endif
  n = spd_geopack_index_input(vsw, by, bz)
  speed = reform(double(vsw), n)
  imf_y = reform(double(by), n)
  imf_z = reform(double(bz), n)
  ; As in GETG and GETW, a nonfinite input or a negative speed makes the
  ; sample missing (NaN), so it gives NaN in each full window that contains it.
  coupling = replicate(!values.d_nan, n)
  usable = spd_geopack_finite_double(speed, /nonnegative) and spd_geopack_finite_double(imf_y) and $
    spd_geopack_finite_double(imf_z)
  good = where(usable, n_good)
  if n_good gt 0 then begin
    bt = sqrt(imf_y[good]^2d0 + imf_z[good]^2d0)
    clock = atan(imf_y[good], imf_z[good])
    halfsin2 = sin(clock / 2d0)^2d0
    coupling[good] = 0.86d0 * (speed[good] / 400d0)^(4d0/3d0) * $
      (bt / 5d0)^(2d0/3d0) * halfsin2^(4d0/3d0)
  endif
  nindex = spd_geopack_index_average(coupling, 7L, 0L)
end
