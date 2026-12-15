;+
; Procedure:
;     spd_geopack_t96_mgnp
;
; Purpose:
;     T96 magnetopause: the boundary point with the same spheroidal
;     coordinate tau as the given position, its distance and whether the
;     position is inside. Replacement for GEOPACK_T96_MGNP of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_t96_mgnp, xn_pd, vel, x, y, z, xm, ym, zm, dist, id
;
; Inputs:
;     xn_pd: Solar wind proton density (cm^-3) in speed mode, or dynamic
;         pressure (nPa) in pressure mode.
;     vel: Solar wind speed (km/s). A finite negative value selects pressure mode.
;     x, y, z: Position (Earth radii), GSM for the 2005 routine, GSW for _08.
;
; Outputs:
;     xm, ym, zm: Boundary point (Earth radii).
;     dist: Distance from the position to that point (Earth radii).
;     id: +1 inside the magnetopause or on it, -1 outside, 0 for an
;         invalid input: a nonfinite value, or a pressure (given, or
;         computed from density and speed) that is not positive. For an
;         invalid input, xm, ym, zm and dist are NaN at that point; the other
;         points are computed. Inputs of different lengths raise an error.
;
; Keywords:
;     help: Print the calling sequence and return.
;
; Notes:
;     The boundary is an ellipsoid of revolution joined to a cylinder
;     tailward of the ellipsoid center, scaled with (Pdyn/2)^-0.14, as in
;     T96_MGNP of GEOPACK. A point exactly on the boundary gets ID = +1 on
;     both parts, as in spd_geopack_shuetal_mgnp. The DLM returns +1 for a
;     point exactly on the ellipsoid but -1 for one exactly on the cylinder.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_t96_mgnp.pro $
;-

pro spd_geopack_t96_mgnp, xn_pd, vel, x, y, z, xm, ym, zm, dist, id, help=help
  compile_opt idl2
  if keyword_set(help) then begin
    print, 'spd_geopack_t96_mgnp, xn_pd, vel, x, y, z, xm, ym, zm, dist, id'
    return
  endif
  dims = spd_geopack_dims(x, y, z, xn_pd, vel, count=count)
  if count eq 1 then dims = 0L
  xx = spd_geopack_components(x, count)
  yy = spd_geopack_components(y, count)
  zz = spd_geopack_components(z, count)
  pressure = spd_geopack_components(xn_pd, count)
  speed = spd_geopack_components(vel, count)
  valid = spd_geopack_mgnp_valid(xx, yy, zz, pressure, speed, n_valid)
  result_x = replicate(!values.d_nan, count)
  result_y = result_x
  result_z = result_x
  result_dist = result_x
  result_id = lonarr(count)

  if n_valid gt 0 then begin
    if n_valid lt count then begin
      xx = xx[valid]
      yy = yy[valid]
      zz = zz[valid]
      pressure = pressure[valid]
    endif

    scale = (pressure/2d0)^(-0.14d0)
    focal_length = 70d0*scale
    join_x = (5.48d0 - 70d0)*scale
    sigma_mp = 1.08d0
    cyl_radius = focal_length*sqrt((sigma_mp*sigma_mp) - 1d0)
    rho = sqrt((yy*yy) + (zz*zz))
    azimuth = atan(yy, zz)
    axis = where(rho eq 0d0, n_axis)
    if n_axis gt 0 then azimuth[axis] = 0d0
    x_boundary = xx
    rho_boundary = cyl_radius
    ; A point on the boundary counts as inside on the cylinder too, as on the
    ; ellipsoid below (the DLM's T96_MGNP returns -1 here but +1 there).
    inside = rho le cyl_radius

    ; Elliptical coordinates are sums and differences of distances to the foci.
    front = where(xx ge join_x, n_front)
    if n_front gt 0 then begin
      xi = (xx[front] - join_x[front])/focal_length[front]
      eta = rho[front]/focal_length[front]
      far = sqrt((xi+1d0)^2d0 + (eta*eta))
      near = sqrt((xi-1d0)^2d0 + (eta*eta))
      tau = (far-near)/2d0
      ; Along the sunward axis tau reaches exactly one outside the focus.
      ; A roundoff error here would give the nose a spurious transverse offset.
      on_axis = where(eta eq 0d0, n_axial)
      if n_axial gt 0 then tau[on_axis] = xi[on_axis] < 1d0
      x_boundary[front] = join_x[front] + focal_length[front]*sigma_mp*tau
      rho_boundary[front] = cyl_radius[front]*sqrt((1d0-(tau*tau)) > 0d0)
      inside[front] = (far+near)/2d0 le sigma_mp
    endif
    y_boundary = rho_boundary*sin(azimuth)
    z_boundary = rho_boundary*cos(azimuth)
    result_x[valid] = x_boundary
    result_y[valid] = y_boundary
    result_z[valid] = z_boundary
    result_dist[valid] = sqrt((xx-x_boundary)^2d0 + (yy-y_boundary)^2d0 + (zz-z_boundary)^2d0)
    result_id[valid] = 2L*long(inside)-1L
  endif

  dist = spd_geopack_form(result_dist, dims)
  xm = spd_geopack_form(result_x, dims)
  ym = spd_geopack_form(result_y, dims)
  zm = spd_geopack_form(result_z, dims)
  id = spd_geopack_form(result_id, dims)
end
