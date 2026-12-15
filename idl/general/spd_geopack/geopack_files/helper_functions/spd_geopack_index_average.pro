;+
; Function:
;     spd_geopack_index_average
;
; Purpose:
;     Running mean of WIDTH samples ending LAG samples before each sample
;     (LAG = 0 includes the current sample). Samples without a full window
;     are 0; a NaN affects only the windows that contain it.
;
; Calling Sequence:
;     result = spd_geopack_index_average(driver, width, lag)
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_index_average.pro $
;-

function spd_geopack_index_average, driver, width, lag
  compile_opt idl2

  count = n_elements(driver)
  ; As in the DLM, samples without a full window are zero.
  result = dblarr(count)
  if count lt width + lag then return, result

  ; An uncentered boxcar averages the current and preceding samples.
  ; Incomplete windows start at zero. LAG omits the newest observations.
  samples = double(driver[0:count-lag-1L])
  result[lag] = convol(samples, replicate(1d0, width), double(width), center=0)
  return, result
end
