; Return the orthogonal projector onto the plane spanned by the two basis vectors.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/spd_orbital_projection.pro $
function spd_orbital_projection, basis
  compile_opt idl2
  bt = transpose(basis)
  return, basis ## invert(bt ## basis) ## bt
end
