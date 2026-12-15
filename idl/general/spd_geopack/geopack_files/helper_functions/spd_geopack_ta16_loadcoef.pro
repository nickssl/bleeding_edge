;+
; Procedure:
;     spd_geopack_ta16_loadcoef
;
; Purpose:
;     Load the 23,328 TA16 RBF coefficients and invalidate the derived
;     weights. The previous fit is kept if reading or validation fails.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_ta16_loadcoef.pro $
;-

pro spd_geopack_ta16_loadcoef, filename, new_version
  compile_opt idl2
  common spd_geopack_ta16_basis_cache, grid, version, coeff, last_tilt, nodes, last_inputs, tor, pol

  coeff = reform(spd_geopack_read_fit(filename, 23328L), 1296, 18)
  version = new_version
  last_inputs = !null
end
