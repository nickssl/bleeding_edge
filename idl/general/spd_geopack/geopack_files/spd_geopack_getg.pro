;+
; Procedure:
;     spd_geopack_getg
;
; Purpose:
;     G1 and G2 driving parameters of T01, or G2 and G3 of the storm-time T01.
;     Replacement for GEOPACK_GETG of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_getg, vsw, by, bz, gindex
;     spd_geopack_getg, nsw, vsw, bz, gindex, /storm
;
; Inputs:
;     vsw: Solar wind speed (km/s), five-minute samples.
;     by, bz: IMF By and Bz (nT).
;     nsw: Solar wind proton density (cm^-3), with /STORM.
;
; Outputs:
;     gindex: [n,2] array. Each row averages the twelve preceding samples
;         (the hour before the current sample); the first twelve rows are zero.
;         A full window containing nonfinite Bz, or negative or nonfinite
;         speed, gives NaN for both indices. A missing By affects only
;         ordinary G1. Negative or nonfinite storm density gives NaN for
;         G3 in that window. Infinite inputs are treated as missing.
;         T01: G1 = <V h(Bt) sin^3(theta/2)> with h(B) = (B/40)^2/(1+B/40) and
;         theta the IMF clock angle in [0, 2 pi], and G2 = <0.005 V Bs>.
;         /STORM: G2 = <V Bs>/200 and G3 = <N V Bs>/2000. Bs = max(-Bz, 0).
;
; Keywords:
;     storm: Compute the storm-time T01 parameters.
;     help: Print the calling sequence and return.
;
; References:
;     Tsyganenko (2002), J. Geophys. Res., 107(A8), 1176, doi:10.1029/2001JA000220.
;     Tsyganenko, Singer and Kasper (2003), doi:10.1029/2002JA009808.
;
; Notes:
;     sin(theta/2) is non-negative for both signs of By. The DLM returns a
;     negative G1 when By < 0.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_getg.pro $
;-

pro spd_geopack_getg, a, b, bz, gindex, storm=storm, help=help
  compile_opt idl2
  if keyword_set(help) then begin
    print, 'spd_geopack_getg, vsw, by, bz, gindex [, /storm]'
    print, 'With /storm the first two inputs are nsw and vsw.'
    return
  endif
  n = spd_geopack_index_input(a, b, bz)
  first = reform(double(a), n)
  second = reform(double(b), n)
  imf_z = reform(double(bz), n)
  speed = keyword_set(storm) ? second : first
  good_bz = spd_geopack_finite_double(imf_z)
  good_speed = spd_geopack_finite_double(speed, /nonnegative)
  ; The other input is the storm density (nonnegative) or the ordinary By.
  good_other = keyword_set(storm) ? spd_geopack_finite_double(first, /nonnegative) : spd_geopack_finite_double(second)
  south = replicate(!values.d_nan, n)
  index = where(good_bz, count)
  if count gt 0 then south[index] = (-imf_z[index]) > 0d0
  index = where(~good_speed, count)
  if count gt 0 then speed[index] = !values.d_nan
  gindex = dblarr(n,2)
  if keyword_set(storm) then begin
    density = first
    index = where(~good_other, count)
    if count gt 0 then density[index] = !values.d_nan
    one = speed * south / 200d0
    two = density * speed * south / 2000d0
  endif else begin
    one = replicate(!values.d_nan, n)
    index = where(good_bz and good_speed and good_other, count)
    if count gt 0 then begin
      by_i = second[index]
      bz_i = imf_z[index]
      bt40 = sqrt(by_i^2d0 + bz_i^2d0) / 40d0
      h = (bt40*bt40) / (1d0 + bt40)
      ; G1 depends on the angle from northward IMF, which is the same for either sign of By.
      clock = atan(abs(by_i), bz_i)
      one[index] = speed[index] * h * sin(clock/2d0)^3d0
    endif
    two = 0.005d0 * speed * south
  endelse
  gindex[*, 0] = spd_geopack_index_average(one, 12L, 1L)
  gindex[*, 1] = spd_geopack_index_average(two, 12L, 1L)
end
