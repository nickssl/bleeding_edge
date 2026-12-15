;+
; Procedure:
;     spd_plot_orbital_vf
;
; Purpose:
;     Plot model field vectors projected into the plane defined by three
;     sampled spacecraft positions.
;
; Inputs:
;     orbit:  Tplot data structure with times in X and Cartesian positions in Y.
;     field:  Tplot data structure with a Cartesian field at each orbit time.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/spd_plot_orbital_vf.pro $
;-

pro spd_plot_orbital_vf, orbit, field
  compile_opt idl2

  count = n_elements(orbit.x)
  origin = orbit.y[0, *]
  basis = [orbit.y[floor(count / 3), *] - origin, $
    orbit.y[floor(2 * count / 3), *] - origin]
  ; Apply the same orthogonal projection to positions and field vectors.
  projection = spd_orbital_projection(basis)
  positions = projection ## orbit.y
  vectors = projection ## field.y

  ivector, interpol(vectors[*, 0], 20), interpol(vectors[*, 1], 20), $
    interpol(positions[*, 0], 20), interpol(positions[*, 1], 20), renderer=1
end
