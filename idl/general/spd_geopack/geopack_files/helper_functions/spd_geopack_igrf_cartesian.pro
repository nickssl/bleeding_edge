;+
; Function:
;     spd_geopack_igrf_cartesian
;
; Purpose:
;     IGRF field at Cartesian positions of a rotated frame (GSM or GSW).
;     TO_GEO rotates the position to GEO; its transpose rotates the field back.
;     POSITION is one 3-vector (result: 3-vector) or a [3, n] array (result:
;     [3, n]). The rotations are written as explicit three-term sums, so a
;     point gives the same bits alone or inside an array.
;
; Calling Sequence:
;     b = spd_geopack_igrf_cartesian(position, to_geo, g, h)
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_igrf_cartesian.pro $
;-

function spd_geopack_igrf_cartesian, position, to_geo, g, h
  compile_opt idl2

  single = n_elements(position) eq 3
  if single then begin
    ; One point (field-line tracing): the arithmetic of the array path
    ; below with scalars, without its array bookkeeping.
    x = double(position[0])
    y = double(position[1])
    z = double(position[2])
    gx = to_geo[0, 0]*x + to_geo[0, 1]*y + to_geo[0, 2]*z
    gy = to_geo[1, 0]*x + to_geo[1, 1]*y + to_geo[1, 2]*z
    gz = to_geo[2, 0]*x + to_geo[2, 1]*y + to_geo[2, 2]*z
    if ~finite(gx) || ~finite(gy) || ~finite(gz) then return, replicate(!values.d_nan, 3)
    xy = sqrt((gx*gx) + (gy*gy))
    radius = sqrt((xy*xy) + (gz*gz))
    theta = atan(xy, gz)
    phi = (xy ne 0d0) ? atan(gy, gx) : 0d0
    spd_geopack_igrf_point, radius, theta, phi, g, h, radial, south, east
    horizontal = radial*sin(theta) + south*cos(theta)
    fx = horizontal*cos(phi) - east*sin(phi)
    fy = horizontal*sin(phi) + east*cos(phi)
    fz = radial*cos(theta) - south*sin(theta)
    return, [to_geo[0, 0]*fx + to_geo[1, 0]*fy + to_geo[2, 0]*fz, $
      to_geo[0, 1]*fx + to_geo[1, 1]*fy + to_geo[2, 1]*fz, $
      to_geo[0, 2]*fx + to_geo[1, 2]*fy + to_geo[2, 2]*fz]
  endif
  npts = single ? 1L : n_elements(position)/3L
  p = reform(double(position), 3, npts)
  x = reform(p[0, *])
  y = reform(p[1, *])
  z = reform(p[2, *])
  ; GEO position: geo[i] = sum over k of to_geo[i, k] * position[k].
  gx = to_geo[0, 0]*x + to_geo[0, 1]*y + to_geo[0, 2]*z
  gy = to_geo[1, 0]*x + to_geo[1, 1]*y + to_geo[1, 2]*z
  gz = to_geo[2, 0]*x + to_geo[2, 1]*y + to_geo[2, 2]*z
  ; Only finite positions are evaluated (NaN rows stay NaN without
  ; raising floating-point flags).
  field = replicate(!values.d_nan, 3, npts)
  ok = where(finite(gx) and finite(gy) and finite(gz), nok)
  if nok eq 0 then return, single ? reform(field, 3) : field
  if nok lt npts then begin
    gx = gx[ok]
    gy = gy[ok]
    gz = gz[ok]
  endif
  xy = sqrt((gx*gx) + (gy*gy))
  radius = sqrt((xy*xy) + (gz*gz))
  theta = atan(xy, gz)
  ; Longitude 0 on the polar axis.
  phi = dblarr(nok)
  off_axis = where(xy ne 0d0, noff)
  if noff gt 0 then phi[off_axis] = atan(gy[off_axis], gx[off_axis])
  spd_geopack_igrf_point, radius, theta, phi, g, h, radial, south, east
  ; Spherical components to GEO Cartesian.
  horizontal = radial*sin(theta) + south*cos(theta)
  fx = horizontal*cos(phi) - east*sin(phi)
  fy = horizontal*sin(phi) + east*cos(phi)
  fz = radial*cos(theta) - south*sin(theta)
  ; Back to the rotated frame with the transpose of TO_GEO.
  field[0, ok] = reform(to_geo[0, 0]*fx + to_geo[1, 0]*fy + to_geo[2, 0]*fz, 1, nok)
  field[1, ok] = reform(to_geo[0, 1]*fx + to_geo[1, 1]*fy + to_geo[2, 1]*fz, 1, nok)
  field[2, ok] = reform(to_geo[0, 2]*fx + to_geo[1, 2]*fy + to_geo[2, 2]*fz, 1, nok)
  return, single ? reform(field, 3) : field
end
