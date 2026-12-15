;+
; Function:
;     spd_geopack_ta16_grid
;
; Purpose:
;     Construct the northern radial basis function nodes in coefficient order.
;
; Keywords:
;     ring_geometry: Output geometry used to bend northern and southern
;         latitude rings when the dipole tilt changes.
;
; Notes:
;     The TA16 fit uses nine spherical shells and mirrored southern nodes.
;     The last shell is clipped at the quiet reference magnetopause.
;
; References:
;     Tsyganenko and Andreeva (2016), doi:10.1002/2016JA023217.
;-

function spd_geopack_ta16_grid, ring_geometry=geometry
  compile_opt idl2

  ; Each latitude ring starts on the noon meridian. Retain the file's
  ; shell, colatitude, longitude ordering when clipping the outer shell.
  colat = dblarr(145)
  lon = dblarr(145)
  latitude_ring = lonarr(145)
  offset = 0L
  for ring = 0L, 8L do begin
    count = (4L * ring) > 1L
    index = offset + lindgen(count)
    colat[index] = !dpi * ring / 17d0
    lon[index] = 2d0 * !dpi * dindgen(count) / count
    latitude_ring[index] = ring
    offset += count
  endfor

  cosine = sin(colat) * cos(lon)
  angle = acos(cosine)
  shape = sqrt((1d0 + cosine) / 2d0) + 0.0571d0 * sin(2d0 * angle) * (1d0 - exp(-angle))
  boundary = 12.544d0 * 0.5d0^(-0.194d0) * shape^(-0.999d0)
  ratio = (34d0 + !dpi) / (34d0 - !dpi)

  directions = lindgen(145 * 9) mod 145L
  radius = 3.3d0 * ratio^(lindgen(145 * 9) / 145L)
  keep = where(radius le boundary[directions], count)
  if count ne 1296L then message, 'Unexpected TA16 node count.'
  radius = radius[keep]
  directions = directions[keep]
  colat = colat[directions]
  lon = lon[directions]

  ; The bend depends only on radius and colatitude, shared by every node
  ; around a ring. Map the surviving nodes of both hemispheres to their rings.
  if arg_present(geometry) then begin
    ring_id = 9L*(keep / 145L) + latitude_ring[directions]
    sample = uniq(ring_id)
    rings = value_locate(ring_id[sample], ring_id)
    radial_ratio = radius[sample] / 8d0
    hinge = (1d0 - (1d0 + radial_ratio^3)^(1d0/3d0)) / radial_ratio
    node_lon = [lon, lon]
    geometry = {node_ring: [rings, n_elements(sample)+rings], colat: colat[sample], $
      radius: [radius[sample], radius[sample]], hinge: hinge, $
      coslon: cos(node_lon), sinlon: sin(node_lon)}
  endif
  return, {radius: radius, colat: colat, lon: lon}
end


;+
; Procedure:
;     spd_geopack_ta16_field
;
; Purpose:
;     External magnetic field of the TA16 RBF model at one GSM position.
;
; Calling Sequence:
;     spd_geopack_ta16_field, iopt, parmod, ps, x, y, z, bx, by, bz
;
; Inputs:
;     iopt: Version number of the coefficient file (spd_geopack_config);
;         a new value reloads the coefficients.
;     parmod: Pdyn (nPa), SymHc (nT), N-index and IMF By (nT).
;     ps: Dipole tilt (radians).
;     x, y, z: GSM position (Earth radii).
;
; Outputs:
;     bx, by, bz: External field (nT).
;
; Notes:
;     Sum of the toroidal and poloidal radial basis function fields of
;     Tsyganenko and Andreeva (2016), equations 1-8, over 1296 mirrored node
;     pairs; the coefficient table has 18 columns of 1296 rows. The result
;     agrees with the corrected TA16_RBF.f of 23 November 2021.
;
; References:
;     Tsyganenko, N. A., and V. A. Andreeva (2016), An empirical RBF model
;     of the magnetosphere parameterized by interplanetary and ground-based
;     drivers, J. Geophys. Res. Space Physics, 121, doi:10.1002/2016JA023217.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_ta16_field.pro $
;-

pro spd_geopack_ta16_field, iopt, parmod, ps, x, y, z, bx, by, bz
  compile_opt idl2
  common spd_geopack_ta16_basis_cache, grid, version, coeff, last_tilt, nodes, last_inputs, tor, pol
  common spd_geopack_ta16_ring_cache, rings

  if n_elements(rings) eq 0 then grid = spd_geopack_ta16_grid(ring_geometry=rings)
  reload = n_elements(version) eq 0
  if ~reload then reload = iopt ne version
  if reload then begin
    config = spd_geopack_config()
    spd_geopack_ta16_loadcoef, config.ta16, iopt
  endif

  cs = cos(ps)
  sn = sin(ps)
  move = n_elements(last_tilt) eq 0
  if ~move then move = last_tilt ne ps
  if move then begin
    ; Bend each ring once, then distribute its cylindrical radius and height
    ; to the original coefficient rows, including the clipped outer shell.
    offset = -asin(rings.hinge * tan(ps)) * sin(rings.colat)
    theta = [rings.colat + offset, !dpi - rings.colat + offset]
    ring_rho = rings.radius * sin(theta)
    ring_z = rings.radius * cos(theta)
    rho = ring_rho[rings.node_ring]
    nodes = [[rho * rings.coslon], [rho * rings.sinlon], [ring_z[rings.node_ring]]]
    last_tilt = ps
  endif

  first = long(n_elements(parmod) eq 11L)
  inputs = double(parmod[first:first+3L])
  rescale = reload || move || n_elements(last_inputs) eq 0
  if ~rescale then rescale = ~array_equal(inputs, last_inputs)
  if rescale then begin
    ; Fold the even/odd tilt symmetries and IMF penetration into one pair
    ; of weights per node before taking any spatial derivatives.
    pressure = sqrt(inputs[0] / 2d0) - 1d0
    strength = coeff[*, 0:3] + pressure * coeff[*, 4:7] + $
      (inputs[1] / 50d0) * coeff[*, 8:11] + inputs[2] * coeff[*, 12:15]
    even_tor = cs * strength[*, 0]
    odd_tor = sn * strength[*, 1] + inputs[3] * coeff[*, 16]
    odd_pol = cs * strength[*, 2]
    even_pol = sn * strength[*, 3] + inputs[3] * coeff[*, 17]
    tor = [even_tor + odd_tor, even_tor - odd_tor]
    pol = [even_pol + odd_pol, even_pol - odd_pol]
    last_inputs = inputs
  endif

  ; Work in SM. For chi = sqrt(|r-node|^2 + 4^2), g = grad(chi).
  ; The toroidal basis is g cross r. The poloidal basis is
  ; 2g + Hessian(chi) r - r Laplacian(chi), with H = (I - g g') / chi.
  pos = [cs*x - sn*z, y, sn*x + cs*z]
  dx = pos[0] - nodes[*, 0]
  dy = pos[1] - nodes[*, 1]
  dz = pos[2] - nodes[*, 2]
  inv = 1d0 / sqrt(dx^2 + dy^2 + dz^2 + 16d0)
  gx = dx * inv
  gy = dy * inv
  gz = dz * inv
  g_factor = pol * (2d0 - inv * (gx*pos[0] + gy*pos[1] + gz*pos[2]))
  r_factor = -total(pol * inv * (1d0 + 16d0*inv^2), /double)
  weighted_g = [total(tor*gx, /double), total(tor*gy, /double), total(tor*gz, /double)]
  bsm = crossp(weighted_g, pos) + r_factor * pos + $
    [total(g_factor*gx, /double), total(g_factor*gy, /double), total(g_factor*gz, /double)]

  bx = cs*bsm[0] + sn*bsm[2]
  by = bsm[1]
  bz = cs*bsm[2] - sn*bsm[0]
end
