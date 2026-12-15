; Native counterpart of PROJECT_T04S in t04s/t04s_test.pro.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/t04s/spd_project_t04s.pro $
function spd_project_t04s, a, x
  compile_opt idl2
  return, spd_orbital_projection(a) ## x
end
