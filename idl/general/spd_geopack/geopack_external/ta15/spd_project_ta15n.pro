; Native counterpart of PROJECT_TA15N in ta15/ta15n_test.pro.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/ta15/spd_project_ta15n.pro $
function spd_project_ta15n, a, x
  compile_opt idl2
  return, spd_orbital_projection(a) ## x
end
