;+
; Procedure:
;     spd_geopack_shuetal_mgnp
;
; Purpose:
;     Shue et al. (1998) magnetopause: the boundary point near the given
;     position, its distance and whether the position is inside.
;     Replacement for GEOPACK_SHUETAL_MGNP of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_shuetal_mgnp, xn_pd, vel, bzimf, x, y, z, xm, ym, zm, dist, id
;
; Inputs:
;     xn_pd: Solar wind proton density (cm^-3) in speed mode, or dynamic
;         pressure (nPa) in pressure mode.
;     vel: Solar wind speed (km/s). A finite negative value selects pressure mode.
;     bzimf: IMF Bz (nT).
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
;         The origin is inside. On the -X axis a point is inside when the
;         flaring exponent alpha is positive, and outside when alpha < 0
;         (for example IMF Bz above about 82.86 nT, where the surface closes
;         tailward).
;
; Keywords:
;     help: Print the calling sequence and return.
;
; Notes:
;     As SHUETAL_MGNP_08 of GEOPACK-2008, the boundary point starts at the T96
;     magnetopause point and is moved along the local normal of the Shue
;     surface until the step is below 1e-4 RE. Density is converted to
;     pressure with 1.94e-6 N V^2.
;
; References:
;     Shue, J.-H., et al. (1998), J. Geophys. Res., 103, 17691, doi:10.1029/98JA01103.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_shuetal_mgnp.pro $
;-

pro spd_geopack_shuetal_mgnp, xn_pd, vel, bzimf, x, y, z, xm, ym, zm, dist, id, help=help
  compile_opt idl2
  if keyword_set(help) then begin
    print, 'spd_geopack_shuetal_mgnp, xn_pd, vel, bzimf, x, y, z, xm, ym, zm, dist, id'
    return
  endif
  dims = spd_geopack_dims(x, y, z, xn_pd, vel, bzimf, count=count)
  if count eq 1 then dims = 0L
  xx = spd_geopack_components(x, count)
  yy = spd_geopack_components(y, count)
  zz = spd_geopack_components(z, count)
  pressure = spd_geopack_components(xn_pd, count)
  speed = spd_geopack_components(vel, count)
  bz = spd_geopack_components(bzimf, count)
  valid = spd_geopack_mgnp_valid(xx, yy, zz, pressure, speed, n_valid, bz=bz)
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
      bz = bz[valid]
    endif

    nose = (10.22d0 + 1.29d0*tanh(0.184d0*(bz+8.14d0)))*pressure^(-0.15151515d0)
    flaring = (0.58d0 - 0.007d0*bz)*(1d0 + 0.024d0*alog(pressure))
    radius = sqrt((xx*xx) + (yy*yy) + (zz*zz))
    ; The origin is inside.
    inside = replicate(1L, n_valid)
    off_tail = where(xx gt -radius, n_off)
    if n_off gt 0 then inside[off_tail] = radius[off_tail] le $
      nose[off_tail]*(2d0/(1d0 + xx[off_tail]/radius[off_tail]))^flaring[off_tail]
    ; On the -X axis the boundary radius r0 (2/(1+cos theta))^alpha is
    ; infinite for alpha > 0, equal to r0 for alpha = 0 and zero for
    ; alpha < 0 (Bz above about 82.86 nT), where the surface closes.
    tail_axis = where((xx le -radius) and (radius gt 0d0), n_tail)
    if n_tail gt 0 then inside[tail_axis] = (flaring[tail_axis] gt 0d0) or $
      ((flaring[tail_axis] eq 0d0) and (radius[tail_axis] le nose[tail_axis]))

    spd_geopack_t96_mgnp, pressure, -1d0, xx, yy, zz, xt, yt, zt, distance, flag
    boundary_r = reform(sqrt((xt*xt) + (yt*yt) + (zt*zt)), n_valid)
    theta = reform(atan(sqrt((yt*yt) + (zt*zt)), xt), n_valid)
    active = lindgen(n_valid)
    n_active = n_valid
    for iteration = 0L, 999L do begin
      angle = theta[active]
      r = boundary_r[active]
      target = nose[active]*(2d0/(1d0+cos(angle)))^flaring[active]
      slope = -flaring[active]*target*sin(angle)/(r*(1d0+cos(angle)))
      dr = (target-r)/(1d0+(slope*slope))
      dt = dr*slope/r
      boundary_r[active] += dr
      theta[active] += dt
      ; GEOPACK-2008 stopping tolerance: a step shorter than 1e-4 RE.
      unfinished = where(sqrt((dr*dr) + (boundary_r[active]*dt)^2d0) gt 1d-4, n_active)
      if n_active eq 0 then break
      active = active[unfinished]
    endfor
    if n_active gt 0 then message, 'Shue magnetopause iteration did not converge.'
    phi = atan(yy, zz)
    axis = where((yy eq 0d0) and (zz eq 0d0), n_axis)
    if n_axis gt 0 then phi[axis] = 0d0
    xb = boundary_r*cos(theta)
    rho = boundary_r*sin(theta)
    yb = rho*sin(phi)
    zb = rho*cos(phi)
    result_x[valid] = xb
    result_y[valid] = yb
    result_z[valid] = zb
    result_dist[valid] = sqrt((xx-xb)^2d0 + (yy-yb)^2d0 + (zz-zb)^2d0)
    result_id[valid] = 2L*long(inside)-1L
  endif

  dist = spd_geopack_form(result_dist, dims)
  xm = spd_geopack_form(result_x, dims)
  ym = spd_geopack_form(result_y, dims)
  zm = spd_geopack_form(result_z, dims)
  id = spd_geopack_form(result_id, dims)
end
