;+
; Procedure:
;     spd_geopack_sphcar
;
; Purpose:
;     Convert positions between spherical (r, colatitude, longitude) and
;     Cartesian coordinates. Replacement for GEOPACK_SPHCAR of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_sphcar, r, theta, phi, x, y, z, /to_rect
;     spd_geopack_sphcar, x, y, z, r, theta, phi, /to_sphere
;
; Inputs/Outputs:
;     r, theta, phi: Radius, colatitude from +Z and longitude from +X toward
;         +Y in [0, 2 pi) (radians, or degrees with /DEGREE).
;     x, y, z: Cartesian coordinates, same length unit as r.
;
; Keywords:
;     to_rect: Convert spherical to Cartesian.
;     to_sphere: Convert Cartesian to spherical.
;     degree: Angles are in degrees.
;     help: Print the calling sequence and return.
;
; Notes:
;     On the polar axis the longitude is 0. A longitude that would round to
;     2 pi (360 deg) is returned as 0, so it is always in [0, 2 pi).
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_sphcar.pro $
;-

pro spd_geopack_sphcar, a, b, c, d, e, f, to_rect=to_rect, $
  to_sphere=to_sphere, degree=degree, help=help
  compile_opt idl2

  if keyword_set(help) then begin
    print, 'SPD_GEOPACK_SPHCAR, r,theta,phi,x,y,z,/TO_RECT or x,y,z,r,theta,phi,/TO_SPHERE; /DEGREE'
    return
  endif
  if keyword_set(to_rect) eq keyword_set(to_sphere) then $
    message, 'Select exactly one of TO_RECT and TO_SPHERE.'
  dims = spd_geopack_dims(a, b, c, count=count)
  first = spd_geopack_components(a, count)
  second = spd_geopack_components(b, count)
  third = spd_geopack_components(c, count)
  unit = keyword_set(degree) ? !dpi/180d0 : 1d0

  if keyword_set(to_rect) then begin
    equatorial = first*sin(second*unit)
    d = equatorial*cos(third*unit)
    e = equatorial*sin(third*unit)
    f = first*cos(second*unit)
  endif else begin
    equatorial = sqrt((first*first) + (second*second))
    d = sqrt((equatorial*equatorial) + (third*third))
    e = atan(equatorial, third)/unit
    longitude = atan(second, first)
    ; GEOPACK uses the zero meridian on the polar axis.
    axis = where(equatorial eq 0d0, n_axis)
    if n_axis gt 0 then longitude[axis] = 0d0
    f = (longitude + (longitude lt 0d0)*(2d0*!dpi))/unit
    ; A tiny negative longitude rounds to exactly 2 pi (or 360 deg) when
    ; shifted; that direction is longitude 0.
    full_turn = where(f ge (keyword_set(degree) ? 360d0 : 2d0*!dpi), n_full)
    if n_full gt 0 then f[full_turn] = 0d0
  endelse
  d = spd_geopack_form(d, dims)
  e = spd_geopack_form(e, dims)
  f = spd_geopack_form(f, dims)
end
