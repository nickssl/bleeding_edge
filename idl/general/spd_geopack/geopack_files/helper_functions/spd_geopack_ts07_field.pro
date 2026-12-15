;+
; Function:
;     spd_geopack_ts07_bessel_orders
;
; Purpose:
;     Compute integer-order cylindrical Bessel functions for every radial wavenumber.
;-

function spd_geopack_ts07_bessel_orders, x, max_order
  compile_opt idl2
  arguments = double(x)
  orders = dblarr(n_elements(x),max_order+1L)
  ; For the 15th-order shield, generate the lower orders by backward
  ; recurrence (DLMF 10.6.1, 10.74(iv)). BESELJ supplies both starting
  ; values. Evaluate the lowest four orders directly to limit roundoff
  ; when large fitted shielding contributions cancel. Use direct evaluation
  ; throughout near the axis (where high-order seeds can underflow), and
  ; outside this range of positive arguments.
  direct_order = max_order
  xmin = min(arguments, max=xmax)
  if max_order eq 15 && xmin ge 1d-8 && xmax le max_order then begin
    higher = beselj(arguments, max_order, /double)
    current = beselj(arguments, max_order-1L, /double)
    orders[*,max_order] = higher
    orders[*,max_order-1L] = current
    two_over_x = 2d0/arguments
    direct_order = 3L
    for m = max_order-1L, direct_order+2L, -1L do begin
      lower = (m*two_over_x)*current - higher
      orders[*,m-1L] = lower
      higher = current
      current = lower
    endfor
  endif
  for m = 0L, direct_order do orders[*,m] = beselj(arguments,m,/double)
  return, orders
end

;+
; Function:
;     spd_geopack_ts07_cyl_field
;
; Purpose:
;     Evaluate a set of cylindrical shielding modes in the equatorial expansion.
;-

function spd_geopack_ts07_cyl_field, tables, even, x, y, z
  compile_opt idl2
  count = n_elements(tables)/80L
  ; Each column contains five radial wave numbers and their 15 azimuthal harmonics.
  wave = reform(abs(tables[75:79,*]), 5L*count)
  rho = sqrt(x*x+y*y)
  phi = (rho gt 0d0) ? atan(y,x) : 0d0
  values = spd_geopack_ts07_bessel_orders(rho*wave,15L)
  azimuth = dblarr(n_elements(wave))
  radial = azimuth
  vertical = azimuth
  ; The field is the negative gradient of the separated shielding potential.
  for m = 0L,14L do begin
    weights = reform(tables[5*m:5*m+4,*],n_elements(wave))
    phase = m*phi
    trig = cos(phase) + even*(sin(phase)-cos(phase))
    deriv = -sin(phase) + even*(cos(phase)+sin(phase))
    jm = reform(values[*,m],n_elements(wave))
    ; Jm' and m*Jm/argument have finite neighbor-order identities on the axis.
    if m eq 0 then begin
      dj = -values[*,1]
      angular = 0d0
    endif else begin
      dj = 0.5d0*(values[*,m-1]-values[*,m+1])
      angular = 0.5d0*wave*(values[*,m-1]+values[*,m+1])
    endelse
    radial -= weights*wave*dj*trig
    azimuth -= weights*angular*deriv
    vertical -= weights*wave*jm*trig
  endfor
  stretch = sinh(wave*z)
  result = dblarr(count,3)
  result[*,0] = total(reform((cos(phi)*radial-sin(phi)*azimuth)*stretch,5,count),1,/double)
  result[*,1] = total(reform((sin(phi)*radial+cos(phi)*azimuth)*stretch,5,count),1,/double)
  result[*,2] = total(reform(vertical*cosh(wave*z),5,count),1,/double)
  return, result
end

;+
; Function:
;     spd_geopack_ts07_sheet_field
;
; Purpose:
;     Evaluate the unshielded current sheet for one or more Fourier modes.
;-

function spd_geopack_ts07_sheet_field, n, m, even, depth, x, y, z
  compile_opt idl2
  rho = sqrt(x*x+y*y)
  phi = (rho gt 0d0) ? atan(y,x) : 0d0
  k = n/20d0
  kr = k*rho
  distance = sqrt(z*z+depth^2)
  decay = exp(-k*distance)
  ; Azimuthal parity fixes the horizontal and vertical field signs.
  values = spd_geopack_ts07_bessel_orders(kr,max(m)+1L)
  index = lindgen(n_elements(n)) + n_elements(n)*m
  jm = values[index]
  angular = cos(m*phi)*(1d0-even) - sin(m*phi)*even
  gradient = sin(m*phi)*(1d0-even) + cos(m*phi)*even
  transverse = where(m gt 0, nt)
  normal = where(m eq 0, nn)
  radial = 0d0*decay
  azimuth = radial
  vertical = radial
  if nn gt 0 then begin
    radial[normal] = k[normal]*values[normal,1]*z/distance
    vertical[normal] = k[normal]*jm[normal]
  endif
  if nt gt 0 then begin
    neighbors = index[transverse]
    prior = values[neighbors-n_elements(n)]
    next_order = values[neighbors+n_elements(n)]
    ; m*Jm(k*rho)/(k*rho) stays finite at the cylindrical axis.
    angular_ratio = 0.5d0*(prior+next_order)
    dj = 0.5d0*(prior-next_order)
    radial[transverse] = m[transverse]*angular[transverse]*z*dj/distance
    azimuth[transverse] = -m[transverse]*gradient[transverse]*z*angular_ratio/distance
    vertical[transverse] = -m[transverse]*angular[transverse]*jm[transverse]
  endif
  result = dblarr(n_elements(n),3)
  result[*,0] = decay*(radial*cos(phi)-azimuth*sin(phi))
  result[*,1] = decay*(radial*sin(phi)+azimuth*cos(phi))
  result[*,2] = decay*vertical
  return, result
end

;+
; Function:
;     spd_geopack_ts07_tail_basis
;
; Purpose:
;     Evaluate the 45 tail modes in GSM, optionally including warp and bend.
;-

function spd_geopack_ts07_tail_basis, position, tilt, depth, hinge, warp, twist, stage
  compile_opt idl2
  common spd_geopack_ts07_static_basis, tables
  ; Use one set of coordinate transformations for every mode in the expansion.
  x = position[0]
  y = position[1]
  z = position[2]
  if stage eq 2 then begin
    r = norm(position)
    latitude = z/r
    rh = hinge - 5.2d0*latitude^2
    ratio = r/rh
    attenuation = (1d0+ratio^3)^(-1d0/3d0)
    sine = sin(tilt)*attenuation
    cosine = sqrt(1d0-sine^2)
    xb = x*cosine-z*sine
    zb = x*sine+z*cosine
    dr = -ratio^2*attenuation^4/rh
    drh = -ratio*dr
    grad = (sin(tilt)/cosine)*(dr+drh*10.4d0*latitude^2/r)*position/r
    grad[2] -= sin(tilt)/cosine*drh*10.4d0*latitude/r
    dx = [cosine,0d0,-sine] - zb*grad
    dz = [sine,0d0,cosine] + xb*grad
    x = xb
    z = zb
  endif
  if stage ge 1 then begin
    rho = sqrt(y^2+z^2)
    phi = (rho gt 0d0) ? atan(z,y) : 0d0
    cp = cos(phi)
    sp = sin(phi)
    factor = warp*sin(tilt)
    scale4 = 20d0^4
    g = rho/(rho^4+scale4)
    angle = phi + factor*rho^2*g*cp + twist*x/10d0
    da = 1d0-factor*rho^2*g*sp
    dr = factor*g^2*(3d0*scale4-rho^4)*cp
    ca = cos(angle)
    sa = sin(angle)
    y = rho*ca
    z = rho*sa
  endif
  ; Five symmetric modes precede 20 odd and 20 even modes; m varies fastest.
  pair = lindgen(20)
  n = [lindgen(5)+1L, pair/4L+1L, pair/4L+1L]
  m = [lonarr(5), pair mod 4L+1L, pair mod 4L+1L]
  even = [bytarr(25), replicate(1b,20)]
  field = spd_geopack_ts07_sheet_field(n,m,even,depth,x,y,z)
  parity = reform(replicate(1d0,5) # double(even),225)
  field += spd_geopack_ts07_cyl_field(tables,parity,x,y,z)
  if stage ge 1 then begin
    bx = field[*,0]
    radial = field[*,1]*ca+field[*,2]*sa
    azimuth = field[*,2]*ca-field[*,1]*sa-rho*(bx*twist/10d0+radial*dr)
    field[*,0] = da*bx
    field[*,1] = da*radial*cp-azimuth*sp
    field[*,2] = da*radial*sp+azimuth*cp
  endif
  if stage eq 2 then begin
    ; The cofactor matrix of the position map preserves magnetic flux.
    bx = field[*,0]
    by = field[*,1]
    bz = field[*,2]
    cross = crossp(dz,dx)
    field[*,0] = dz[2]*bx-dx[2]*bz+cross[0]*by
    field[*,1] = cross[1]*by
    field[*,2] = dx[0]*bz-dz[0]*bx+cross[2]*by
  endif
  return, field
end

;+
; Function:
;     spd_geopack_ts07_r_s_2015
;
; Purpose:
;     Map spherical radius into the deformed field-aligned current cone.
;-

function spd_geopack_ts07_r_s_2015, coefficients, r, theta
  compile_opt idl2
  a = (n_elements(coefficients) eq 32L) ? coefficients[1:31] : coefficients
  r2 = r^2
  constant = r+a[1]/r+a[2]*r/sqrt(r2+a[10]^2)+a[3]*r/(r2+a[11]^2)
  first = a[4]+a[5]/r+a[6]*r/sqrt(r2+a[12]^2)+a[7]*r/(r2+a[13]^2)
  second = a[8]*r/sqrt(r2+a[14]^2)+a[9]*r/(r2+a[15]^2)^2
  return, constant + first*cos(theta) + second*cos(2d0*theta)
end

;+
; Function:
;     spd_geopack_ts07_theta_s_2015
;
; Purpose:
;     Map colatitude into the deformed field-aligned current cone.
;-

function spd_geopack_ts07_theta_s_2015, coefficients, r, theta
  compile_opt idl2
  a = (n_elements(coefficients) eq 32L) ? coefficients[1:31] : coefficients
  r2 = r^2
  first = a[16]+a[17]/r+a[18]/r2+a[19]*r/sqrt(r2+a[26]^2)
  second = a[20]+a[21]*r/sqrt(r2+a[27]^2)+a[22]*r/(r2+a[28]^2)
  third = a[23]+a[24]/r+a[25]*r/(r2+a[29]^2)
  return, theta + first*sin(theta) + second*sin(2d0*theta) + third*sin(3d0*theta)
end

;+
; Procedure:
;     spd_geopack_ts07_fialcos_2015
;
; Purpose:
;     Evaluate the angular magnetic field of a finite-width conical current sheet.
;-

pro spd_geopack_ts07_fialcos_2015, r, theta, phi, btheta, bphi, n, theta0, dt, symmetric=symmetric
  compile_opt idl2
  t = tan(theta/2d0)
  power = t^n
  ; Tsyganenko (1991), Eq. 15. Match the potential and its slope at the sheet edges.
  if theta lt theta0-dt then begin
    potential = power
    slope = n*power/sin(theta)
  endif else begin
    low = tan((theta0-dt)/2d0)
    high = tan((theta0+dt)/2d0)
    width = high-low
    lower = low^(2L*n+1L)/power
    if theta lt theta0+dt then begin
      potential = (power*(high-t)+(power*t-lower)/(2L*n+1L))/width
      slope = 0.5d0*n*(1d0+t^2)/width * $
        (power*(high-t)/t-(power-lower/t)/(2L*n+1L))
    endif else begin
      potential = (high^(2L*n+1L)/power-lower)/((2L*n+1L)*width)
      slope = -n*potential/sin(theta)
    endelse
  endelse
  phase = n*phi
  if keyword_set(symmetric) then phase -= !dpi/2d0
  btheta = 800d0*n*potential*cos(phase)/(r*sin(theta))
  bphi = -800d0*slope*sin(phase)/r
end

;+
; Procedure:
;     spd_geopack_ts07_one_cone_2015
;
; Purpose:
;     Evaluate a deformed polar current cone, including its field transformation.
;-

pro spd_geopack_ts07_one_cone_2015, coefficients, x, y, z, bx, by, bz, symmetric=symmetric
  compile_opt idl2
  common spd_geopack_ts07_modenum, mode
  common spd_geopack_ts07_dtheta, width
  rho = sqrt(x^2+y^2)
  r = sqrt(rho^2+z^2)
  theta = atan(rho,z)
  phi = (rho gt 0d0) ? atan(y,x) : 0d0
  a = (n_elements(coefficients) eq 32L) ? coefficients[1:31] : coefficients
  h = 1d-6
  ; Sample the two one-dimensional derivatives together at the same physical point.
  radius = [r,r+h,r-h,r,r]
  angle = [theta,theta,theta,theta+h,theta-h]
  rs = spd_geopack_ts07_r_s_2015(a,radius,angle)
  ts = spd_geopack_ts07_theta_s_2015(a,radius,angle)
  drdr = (rs[1]-rs[2])/(2d0*h)
  drdt = (rs[3]-rs[4])/(2d0*h)
  dtdr = (ts[1]-ts[2])/(2d0*h)
  dtdt = (ts[3]-ts[4])/(2d0*h)
  spd_geopack_ts07_fialcos_2015, rs[0], ts[0], phi, bt0, bp0, mode, a[30], width, symmetric=symmetric
  scale = rs[0]/r
  scale_theta = scale*sin(ts[0])/sin(theta)
  br = -bt0*scale_theta*drdt/r
  bt = bt0*scale_theta*drdr
  bp = bp0*scale*(drdr*dtdt-drdt*dtdr)
  horizontal = br*(rho/r)+bt*(z/r)
  bx = a[0]*(horizontal*cos(phi)-bp*sin(phi))
  by = a[0]*(horizontal*sin(phi)+bp*cos(phi))
  bz = a[0]*(br*(z/r)-bt*(rho/r))
end

;+
; Function:
;     spd_geopack_ts07_cart_field
;
; Purpose:
;     Sum nine Cartesian shielding harmonics and rotate their field into GSM.
;-

function spd_geopack_ts07_cart_field, position, angle, yscale, zscale, amplitude, even_y, even_z, extended
  compile_opt idl2
  c = cos(angle)
  s = sin(angle)
  x = c*position[0]-s*position[2]
  y = position[1]
  z = s*position[0]+c*position[2]
  mode = lindgen(9)
  ky = 1d0/yscale[mode/3]
  kz = 1d0/zscale[mode mod 3]
  kx = sqrt(ky^2+kz^2)
  ; The Cartesian harmonics are gradients of a potential satisfying Laplace's equation.
  fy = even_y ? cos(ky*y) : sin(ky*y)
  dy = even_y ? -sin(ky*y) : cos(ky*y)
  fz = even_z ? cos(kz*z) : sin(kz*z)
  dz = even_z ? -sin(kz*z) : cos(kz*z)
  hx = kx*fy*fz
  hy = ky*dy*fz
  hz = kz*fy*dz
  if extended then begin
    ; The perpendicular dipole shield uses three z-weighted basis functions.
    i = [2L,5L,8L]
    hx[i] = fy[i]*(kx[i]*z*dz[i]+fz[i]*kz[i]*(x+1d0/kx[i]))
    hy[i] = ky[i]*dy[i]*(z*dz[i]+x*kz[i]*fz[i]/kx[i])
    hz[i] = fy[i]*(dz[i]*(1d0+x*kz[i]^2/kx[i])-z*kz[i]*fz[i])
  endif
  a = -amplitude*exp(x*kx)
  bx = total(a*hx,/double)
  bz = total(a*hz,/double)
  return, [c*bx+s*bz,total(a*hy,/double),c*bz-s*bx]
end

;+
; Function:
;     spd_geopack_ts07_fac_shield
;
; Purpose:
;     Evaluate the shielding of one field-aligned-current mode.
;-

function spd_geopack_ts07_fac_shield, a, offset, tilt, position, symmetric
  compile_opt idl2
  series = 4L*lindgen(9)
  c = cos(tilt)
  weight = a[series]+offset*a[series+1]+c*(a[series+2]+offset*a[series+3])
  field = spd_geopack_ts07_cart_field(position,tilt*a[84],a[72:74],a[75:77],weight,(symmetric eq 0),0,0)
  series += 36L
  weight = sin(tilt)*(a[series]+offset*a[series+1]+2d0*c*(a[series+2]+offset*a[series+3]))
  field += spd_geopack_ts07_cart_field(position,tilt*a[85],a[78:80],a[81:83],weight,(symmetric eq 0),1,0)
  return, symmetric ? -field : field
end

;+
; Procedure:
;     spd_geopack_ts07_twocones_2015
;
; Purpose:
;     Combine the northern and southern conical-current fields with equatorial symmetry.
;-

pro spd_geopack_ts07_twocones_2015, a, x, y, z, bx, by, bz, symmetric=symmetric
  compile_opt idl2
  spd_geopack_ts07_one_cone_2015, a, x, y, z, north_x, north_y, north_z, symmetric=symmetric
  spd_geopack_ts07_one_cone_2015, a, x, y, -z, south_x, south_y, south_z, symmetric=symmetric
  bx = north_x-south_x
  by = north_y-south_y
  bz = north_z+south_z
end

;+
; Function:
;     spd_geopack_ts07_fac_modes
;
; Purpose:
;     Evaluate shielded or unshielded region 1 and region 2 current modes.
;-

function spd_geopack_ts07_fac_modes, region, mode, symmetric, tilt, position, scale, unshielded=unshielded
  compile_opt idl2
  common spd_geopack_ts07_fac_fits, cones, odd_shields, even_shields
  common spd_geopack_ts07_modenum, cone_mode
  common spd_geopack_ts07_dtheta, width
  if n_elements(cones) eq 0 then begin
    cone_values = dblarr(31,4)
    odd_values = dblarr(86,4)
    even_values = dblarr(86,4)
    for j = 0L,3L do begin
      label = strtrim(j/2L+1L,2)+strtrim(j mod 2L+1L,2)
      cone_values[*,j] = spd_geopack_model_coeff('t01_birk_1n2_a'+label,31L,/zero_based)
      odd_values[*,j] = spd_geopack_model_coeff('t01_birk_tot_sh'+label,86L,/zero_based)
      even_values[*,j] = spd_geopack_model_coeff('ts07_birtotsy_2015_sh'+label,86L,/zero_based)
    endfor
    cones = cone_values
    odd_shields = odd_values
    even_shields = even_values
  endif
  ; Stretch the current oval to its fitted size and impose its day-night asymmetry.
  p = position*scale
  r = norm(p)
  rho = sqrt(p[0]^2+p[2]^2)
  phi = (rho gt 0d0) ? atan(-p[2],p[0]) : 0d0
  cp = cos(phi)
  sp = sin(phi)
  cone_mode = mode
  width = (region eq 1) ? .06d0 : .09d0
  asymmetry = ((region eq 1) ? .055d0 : .030d0) + .49d0*(rho^2-1d0)/(49d0+rho^2)
  q = (r-1d0)/10d0
  factor = (1d0+q^3)^(-1d0/3d0)
  angle = phi-asymmetry*sp-.9d0*tilt*factor
  ca = cos(angle)
  sa = sin(angle)
  dphi = 1d0-asymmetry*cp
  gradient = .09d0*tilt*q^2*factor^4/r
  dr = -49d0*rho*sp/(49d0+rho^2)^2 + gradient*rho
  dy = gradient*p[1]
  i = 2L*(region-1L)+mode-1L
  spd_geopack_ts07_twocones_2015, cones[*,i], rho*ca, p[1], -rho*sa, bx, by, bz, symmetric=symmetric
  radial = bx*ca-bz*sa
  azimuth = -bx*sa-bz*ca-rho*(by*dy+radial*dr)
  field = scale*[radial*dphi*cp-azimuth*sp,by*dphi,-radial*dphi*sp-azimuth*cp]
  if ~keyword_set(unshielded) then begin
    offset = scale-((region eq 1) ? 1.1d0 : 1d0)
    fit = symmetric ? even_shields[*,i] : odd_shields[*,i]
    field += spd_geopack_ts07_fac_shield(fit,offset,tilt,position,symmetric)
  endif
  return, field
end

;+
; Procedure:
;     spd_geopack_ts07_shlcar3x3_2015
;
; Purpose:
;     Evaluate the Chapman-Ferraro shielding of the tilted dipole.
;-

pro spd_geopack_ts07_shlcar3x3_2015, x, y, z, ps, bx, by, bz
  compile_opt idl2
  common spd_geopack_ts07_dipole_fit, a
  if n_elements(a) eq 0 then a = spd_geopack_model_coeff('t01_shlcar3x3_01_a',50L,/zero_based)
  pairs = 2L*lindgen(9)
  c = cos(ps)
  perpendicular = a[pairs]+c*a[pairs+1]
  parallel = sin(ps)*(a[pairs+18]+2d0*c*a[pairs+19])
  p = [x,y,z]
  field = spd_geopack_ts07_cart_field(p,ps*a[48],a[36:38],a[39:41],perpendicular,1,0,1)
  field += spd_geopack_ts07_cart_field(p,ps*a[49],a[42:44],a[45:47],parallel,1,1,0)
  bx = field[0]
  by = field[1]
  bz = field[2]
end

;+
; Function:
;     spd_geopack_ts07_eval
;
; Purpose:
;     Combine the pressure-scaled shielding, tail and field-aligned current contributions.
;-

function spd_geopack_ts07_eval, fit, selector, tilt, pressure, position
  compile_opt idl2
  scale = (pressure/2d0)^.155d0
  p = position*scale
  field = dblarr(3)
  if selector eq 0 || selector eq 1 then begin
    spd_geopack_ts07_shlcar3x3_2015, p[0], p[1], p[2], tilt, bx, by, bz
    field += fit[0]*(scale^3*[bx,by,bz])
  endif
  if selector eq 0 || selector eq 2 then begin
    tail = spd_geopack_ts07_tail_basis(p,tilt,fit[95],fit[96],fit[97],fit[100],2)
    weights = fit[1:45] + (sqrt(pressure/2d0)-1d0)*fit[46:90]
    field += transpose(tail) # weights
  endif
  if selector eq 0 || selector eq 3 then begin
    ; Of the eight available FAC modes, only these four enter the published fit.
    fac = dblarr(3,4)
    fac[*,0] = spd_geopack_ts07_fac_modes(1L,1L,0b,tilt,p,fit[98])
    fac[*,1] = spd_geopack_ts07_fac_modes(1L,2L,0b,tilt,p,fit[98])
    fac[*,2] = spd_geopack_ts07_fac_modes(2L,1L,0b,tilt,p,fit[99])
    fac[*,3] = spd_geopack_ts07_fac_modes(2L,1L,1b,tilt,p,fit[99])
    field += fac # fit[91:94]
  endif
  return, field
end

;+
; Procedure:
;     spd_geopack_ts07_field
;
; Purpose:
;     External magnetic field of the TS07D model at one GSM position for the
;     dynamic fit loaded by spd_geopack_ts07_loadcoef.
;
; Calling Sequence:
;     spd_geopack_ts07_field, options, par, ps, x, y, z, bx, by, bz
;
; Inputs:
;     options: Source selectors; options[0] is IOPGEN (0 all, 1 dipole
;         shielding, 2 equatorial expansion, 3 field-aligned currents).
;     par: par[0] is Pdyn (nPa).
;     ps: Dipole tilt (radians).
;     x, y, z: GSM position (Earth radii).
;
; Outputs:
;     bx, by, bz: External field (nT).
;
; Notes:
;     Cylindrical Bessel functions use double-precision BESELJ values and
;     backward recurrence in the 15th-order shielding expansion.
;
; References:
;     Tsyganenko, N. A., and M. I. Sitnov (2007), J. Geophys. Res., 112,
;     A06225, doi:10.1029/2007JA012260.
;
; License:
;     This code implements the TS07D model as distributed in the ARGUS
;     repository (https://github.com/grantkstephens/ARGUS, commit c1e5d15,
;     src/ts07 and related routines). ARGUS license:
;
;     BSD 3-Clause License
;
;     Copyright (c) 2023, Grant Stephens,
;                   2023, Mikhail Sitnov,
;                   2023, Nikolai Tsyganenko,
;                   2023, The Johns Hopkins University Applied Physics Laboratory LLC
;
;     Redistribution and use in source and binary forms, with or without
;     modification, are permitted provided that the following conditions are met:
;
;     1. Redistributions of source code must retain the above copyright notice, this
;        list of conditions and the following disclaimer.
;
;     2. Redistributions in binary form must reproduce the above copyright notice,
;        this list of conditions and the following disclaimer in the documentation
;        and/or other materials provided with the distribution.
;
;     3. Neither the name of the copyright holder nor the names of its
;        contributors may be used to endorse or promote products derived from
;        this software without specific prior written permission.
;
;     THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
;     AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
;     IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
;     DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
;     FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
;     DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
;     SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
;     CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
;     OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
;     OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_ts07_field.pro $
;-

pro spd_geopack_ts07_field, options, par, ps, x, y, z, bx, by, bz
  compile_opt idl2
  common spd_geopack_ts07_fit, fit
  config = spd_geopack_config()
  if ~config.dynamicready then message, 'Load time-specific TS07 coefficients with SPD_GEOPACK_TS07_LOADCOEF first.'
  spd_geopack_ts07_tailcoef
  pressure = (n_elements(par) eq 11) ? par[1] : par[0]
  field = spd_geopack_ts07_eval(fit,options[0],ps,pressure,[x,y,z])
  bx = field[0]
  by = field[1]
  bz = field[2]
end
