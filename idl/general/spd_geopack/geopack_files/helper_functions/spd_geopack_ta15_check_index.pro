;+
; Procedure:
;     spd_geopack_ta15_check_index
;
; Purpose:
;     Warn once before extrapolating beyond the upper end of the TA15 fit.
;     A negative Boynton or Newell coupling index is unphysical; the callers
;     give such a row a NaN field (or STATUS 'invalid_input' in TRACE).
;     Missing samples are handled by the callers as well.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_ta15_check_index.pro $
;-
pro spd_geopack_ta15_check_index, model, index, quiet=quiet
  compile_opt idl2
  good = where(finite(index), count)
  if count eq 0 then return
  values = index[good]
  if ~keyword_set(quiet) && max(values) gt 2d0 then message, /informational, $
    model + ' coupling index exceeds 2. Extrapolation may give a nonfinite field.'
end
