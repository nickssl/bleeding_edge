;+
; Procedure:
;     spd_geopack_bspcar
;
; Purpose:
;     Convert spherical vector components (radial, colatitude/southward,
;     longitude/eastward) to Cartesian components at the given colatitude
;     and longitude. Replacement for GEOPACK_BSPCAR of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_bspcar, theta, phi, br, btheta, bphi, bx, by, bz
;
; Inputs:
;     theta, phi: Colatitude and longitude (radians, or degrees with /DEGREE).
;     br, btheta, bphi: Spherical vector components.
;
; Outputs:
;     bx, by, bz: Cartesian vector components, with the dimensions of the inputs.
;
; Keywords:
;     degree: THETA and PHI are in degrees.
;     help: Print the calling sequence and return.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_bspcar.pro $
;-

pro spd_geopack_bspcar, theta, phi, br, bt, bp, bx, by, bz, degree=degree, help=help
  compile_opt idl2

  if keyword_set(help) then begin
    print, 'SPD_GEOPACK_BSPCAR,theta,phi,br,btheta,bphi,bx,by,bz; /DEGREE'
    return
  endif
  dims = spd_geopack_dims(theta, phi, br, bt, bp, count=count)
  unit = keyword_set(degree) ? !dpi/180d0 : 1d0
  t = spd_geopack_components(theta, count)*unit
  p = spd_geopack_components(phi, count)*unit
  radial = spd_geopack_components(br, count)
  south = spd_geopack_components(bt, count)
  east = spd_geopack_components(bp, count)
  horizontal = radial*sin(t) + south*cos(t)
  bx = spd_geopack_form(horizontal*cos(p) - east*sin(p), dims)
  by = spd_geopack_form(horizontal*sin(p) + east*cos(p), dims)
  bz = spd_geopack_form(radial*cos(t) - south*sin(t), dims)
end
