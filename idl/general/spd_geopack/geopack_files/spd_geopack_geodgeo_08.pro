;+
; Procedure:
;     spd_geopack_geodgeo_08
;
; Purpose:
;     Convert between geodetic altitude and latitude (WGS84 ellipsoid) and
;     geocentric radius and colatitude. Replacement for GEOPACK_GEODGEO_08
;     of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_geodgeo_08, h, latitude, r, colatitude, /to_geocentric
;     spd_geopack_geodgeo_08, r, colatitude, h, latitude, /to_geodetic
;
; Inputs/Outputs:
;     h: Altitude above the ellipsoid (km).
;     latitude: Geodetic latitude (radians, or degrees with /DEGREE).
;     r: Geocentric distance (km).
;     colatitude: Geocentric colatitude (radians, or degrees with /DEGREE).
;
; Keywords:
;     to_geocentric: Convert (h, latitude) to (r, colatitude).
;     to_geodetic: Convert (r, colatitude) to (h, latitude). A finite
;         radius must be positive. Any finite colatitude is accepted: it is
;         first reduced modulo 360 deg, and a value in (180, 360) deg is
;         replaced by 360 deg minus the value, i.e. the point is taken on
;         the opposite meridian (longitude + 180 deg). The returned latitude
;         is thus always in [-90, 90] deg and refers to the meridian on which
;         the point lies (colatitude -10 deg gives latitude 80 deg, on the
;         opposite meridian).
;     degree: Angles are in degrees.
;     help: Print the calling sequence and return.
;
; Notes:
;     A nonfinite input gives NaN for both outputs at that point in either
;     direction. The inverse conversion follows GEODGEO_08 of GEOPACK-2008.
;     It returns both outputs as NaN if an iteration has no real solution
;     or the latitude residual exceeds 1e-6 radians after 100 iterations.
;     That tolerance is about 6 m on the ellipsoid; the position error grows
;     with the radius.
;     The inputs are not modified (the DLM converts double-precision angle
;     inputs to radians in place when /DEGREE is set).
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_geodgeo_08.pro $
;-

pro spd_geopack_geodgeo_08, a, b, c, d, to_geocentric = to_geocentric, $
  to_geodetic = to_geodetic, degree = degree, help = help
  compile_opt idl2

  if keyword_set(help) then begin
    print, 'SPD_GEOPACK_GEODGEO_08,h,latitude,r,colatitude,/TO_GEOCENTRIC or r,colatitude,h,latitude,/TO_GEODETIC; /DEGREE. Distances km.'
    return
  endif
  if keyword_set(to_geocentric) eq keyword_set(to_geodetic) then message, 'Select exactly one direction.'
  dims = spd_geopack_dims(a, b, count=count)
  input = spd_geopack_components(a, count)
  unit = keyword_set(degree) ? !dpi/180d0 : 1d0
  angle = spd_geopack_components(b, count)*unit
  equator = 6378.137d0
  beta = 6.73949674228d-3
  eccentricity2 = beta/(1d0+beta)
  active = where(finite(input) and finite(angle), pending)

  if keyword_set(to_geocentric) then begin
    radius = replicate(!values.d_nan, count)
    colatitude = radius
    if pending gt 0 then begin
      phi = angle[active]
      h = input[active]
      prime_vertical = equator/sqrt(1d0-eccentricity2*sin(phi)^2d0)
      xy = (prime_vertical+h)*cos(phi)
      z = (prime_vertical*(1d0-eccentricity2)+h)*sin(phi)
      radius[active] = sqrt((xy*xy)+(z*z))
      colatitude[active] = atan(abs(xy), z)/unit
    endif
    c = spd_geopack_form(radius, dims)
    d = spd_geopack_form(colatitude, dims)
    return
  endif
  if max(finite(input) and (input le 0d0)) then message, 'Geocentric radius must be positive.'
  ; Reduce the colatitude to [0, 180] deg in the input unit, so that 360 or
  ; 400 deg are exactly 0 or 40 deg. A colatitude in (180, 360) deg lies on
  ; the opposite meridian at colatitude 360 deg minus that value.
  period = keyword_set(degree) ? 360d0 : 2d0*!dpi
  colatitude = spd_geopack_components(b, count)
  outside = where(finite(colatitude) and ((colatitude lt 0d0) or (colatitude gt period/2d0)), n_outside)
  if n_outside gt 0 then begin
    reduced = colatitude[outside] mod period
    reduced += (reduced lt 0d0)*period
    reduced = reduced < (period-reduced)
    angle[outside] = reduced*unit
  endif
  target_lat = !dpi/2d0-angle
  surface_lat = target_lat
  height = replicate(!values.d_nan, count)
  latitude = height
  for iteration = 0, 99 do begin
    if pending eq 0 then break
    phi = surface_lat[active]
    radius = input[active]
    ; The ellipsoid normal intersects the point's sphere at this height.
    mu = atan((1d0+beta)*sin(phi), cos(phi))
    rs = equator/sqrt(1d0+beta*sin(phi)^2d0)
    normal = rs*cos(phi-mu)
    discriminant = (normal*normal)+(radius*radius)-(rs*rs)
    ; A negative discriminant means the normal misses the input sphere.
    real_step = finite(discriminant) and (discriminant ge 0d0)
    h = sqrt(discriminant > 0d0)-normal
    delta = atan(rs*sin(phi)+h*sin(mu), rs*cos(phi)+h*cos(mu)) - target_lat[active]
    ; GEOPACK-2008 stopping tolerance: 1e-6 rad in latitude (about 6 m at
    ; the Earth's surface; the position error grows with the radius).
    converged = where(real_step and (abs(delta) le 1d-6), n_converged)
    if n_converged gt 0 then begin
      latitude[active[converged]] = mu[converged]
      height[active[converged]] = h[converged]
    endif
    next = where(real_step and finite(delta) and (abs(delta) gt 1d-6), pending)
    if pending gt 0 then begin
      active = active[next]
      surface_lat[active] -= delta[next]
    endif
  endfor
  c = spd_geopack_form(height, dims)
  d = spd_geopack_form(latitude/unit, dims)
end
