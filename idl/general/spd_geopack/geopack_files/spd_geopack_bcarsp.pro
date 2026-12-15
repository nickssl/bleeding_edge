;+
; Procedure:
;     spd_geopack_bcarsp
;
; Purpose:
;     Convert Cartesian vector components to spherical components (radial,
;     colatitude/southward, longitude/eastward) at the given positions.
;     Replacement for GEOPACK_BCARSP of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_bcarsp, x, y, z, bx, by, bz, br, btheta, bphi
;
; Inputs:
;     x, y, z: Cartesian positions (any length unit). Scalars or arrays.
;     bx, by, bz: Cartesian vector components at those positions.
;
; Outputs:
;     br, btheta, bphi: Spherical vector components, with the dimensions of
;         the inputs.
;
; Keywords:
;     help: Print the calling sequence and return.
;
; Notes:
;     On the polar axis the meridian of zero longitude is used. The origin
;     is not allowed.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_bcarsp.pro $
;-

pro spd_geopack_bcarsp, x, y, z, bx, by, bz, br, bt, bp, help=help
  compile_opt idl2

  if keyword_set(help) then begin
    print, 'SPD_GEOPACK_BCARSP,x,y,z,bx,by,bz,br,btheta,bphi'
    return
  endif
  dims = spd_geopack_dims(x, y, z, bx, by, bz, count=count)
  xx = spd_geopack_components(x, count)
  yy = spd_geopack_components(y, count)
  zz = spd_geopack_components(z, count)
  u = spd_geopack_components(bx, count)
  v = spd_geopack_components(by, count)
  w = spd_geopack_components(bz, count)
  radius = sqrt((xx*xx) + (yy*yy) + (zz*zz))
  if max(radius eq 0d0) then message, 'Spherical vector components are undefined at the origin.'
  rho = sqrt((xx*xx) + (yy*yy))
  meridian = atan(yy, xx)
  axis = where(rho eq 0d0, n_axis)
  if n_axis gt 0 then meridian[axis] = 0d0
  radial_xy = u*cos(meridian) + v*sin(meridian)
  br = spd_geopack_form((xx*u + yy*v + zz*w)/radius, dims)
  bt = spd_geopack_form((zz*radial_xy - rho*w)/radius, dims)
  bp = spd_geopack_form(v*cos(meridian) - u*sin(meridian), dims)
end
