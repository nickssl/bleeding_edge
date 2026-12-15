;+
; Procedure:
;     spd_geopack_t89_t89
;
; Purpose:
;     Evaluate the T89 ring, warped tail, closure and shielding fields for
;     one coefficient set (one IOPT) at any number of points.
;
; Inputs:
;     a: The 30 T89c parameters of one activity level (shared by all points).
;     x, y, z: GSM position (Earth radii), scalars or n-element arrays.
;     tilt: Dipole tilt (radians), scalar or n-element array.
;
; Outputs:
;     fx, fy, fz: External field (nT), one value per point.
;
; Notes:
;     The arithmetic is the scalar T89 code applied element by element, so
;     each point gives the same bits as a call for that point alone. The
;     model is linear in the 17 amplitudes a[0:16]: DER[c,j] is component c
;     of current system j per unit amplitude, and the field is DER # a.
;     IDL's matrix product does not sum in plain sequential order, and its
;     summation changes for more than about 33 rows, so the vectorized
;     product is formed in blocks of 32 points, each as an [m,17] # [17]
;     product, which reproduces the per-point [3,17] # [17] product exactly.
;-

pro spd_geopack_t89_t89, a, x, y, z, tilt, fx, fy, fz
  compile_opt idl2

  n = n_elements(x)
  ; Fixed geometry constants of T89c.
  a02 = 25d0
  xlw2 = 170d0
  rt = 30d0
  xd = 0d0
  xld2 = 40d0
  sxc = 4d0
  xlwc2 = 50d0
  ; Per-unit-amplitude fields of the 17 linear terms, one row per point.
  derx = dblarr(n, 17)
  dery = dblarr(n, 17)
  derz = dblarr(n, 17)
  dyc = a[29]
  dyc2 = dyc ^ 2
  dx = a[17]
  ha02 = 0.5d0 * a02
  rdyc2 = 1d0 / dyc2
  hlwc2m = -0.5d0 * xlwc2
  drdyc2 = -2d0 * rdyc2
  hxlw2m = -0.5d0 * xlw2
  adr = a[18]
  d0 = a[19]
  dd = a[20]
  rc = a[21]
  g = a[22]
  at = a[23]
  dt = d0
  p = a[24]
  delt = a[25]
  q = a[26]
  sx = a[27]
  gam = a[28]
  hxld2m = -0.5d0 * xld2
  adsl = 0d0
  xghs = 0d0
  h = 0d0
  hs = 0d0
  gamh = 0d0
  dbldel = 2d0 * delt
  w1 = -0.5d0 / dx
  w2 = w1 * 2d0
  w4 = -1d0 / 3d0
  w3 = w4 / dx
  w5 = -0.5d0
  w6 = -3d0
  tlt2 = tilt ^ 2
  sps = sin(tilt)
  cps = cos(tilt)
  x2 = x * x
  y2 = y * y
  z2 = z * z
  tps = sps / cps
  htp = tps * 0.5d0
  ; Solar magnetic (SM) X and Z of the point.
  xsm = x * cps - z * sps
  zsm = x * sps + z * cps
  ; Height and gradients of the warped tail sheet.
  xrc = xsm + rc
  xrc16 = xrc ^ 2 + 16d0
  sxrc = sqrt(xrc16)
  y4 = y2 * y2
  y410 = y4 + 10000d0
  sy4 = sps / y410
  gsy4 = g * sy4
  ; The tilt-dependent displacement is measured from the SM equator.
  zs1 = htp * (xrc - sxrc)
  dzsx = -zs1 / sxrc
  zs = zs1 - gsy4 * y4
  d2zsgy = -sy4 / y410 * 40000d0 * y2 * y
  dzsy = g * d2zsgy
  ; Ring current (term 4): radial and vertical factors.
  xsm2 = xsm ^ 2
  dsqt = sqrt(xsm2 + a02)
  fa0 = 0.5d0 * (1d0 + xsm / dsqt)
  ddr = d0 + dd * fa0
  dfa0 = ha02 / dsqt ^ 3
  zr = zsm - zs
  tr = sqrt(zr ^ 2 + ddr ^ 2)
  rtr = 1d0 / tr
  ro2 = xsm2 + y2
  adrt = adr + tr
  adrt2 = adrt ^ 2
  fk = 1d0 / (adrt2 + ro2)
  dsfc = sqrt(fk)
  fc = fk ^ 2 * dsfc
  facxy = 3d0 * adrt * fc * rtr
  xzr = xsm * zr
  yzr = y * zr
  dbxdp = facxy * xzr
  dery[*, 4] = facxy * yzr
  xzyz = xsm * dzsx + y * dzsy
  faq = zr * xzyz - ddr * dd * dfa0 * xsm
  dbzdp = fc * (2d0 * adrt2 - ro2) + facxy * faq
  derx[*, 4] = dbxdp * cps + dbzdp * sps
  derz[*, 4] = dbzdp * cps - dbxdp * sps
  ; Tail current sheet half-thickness D, thickened by the tilt term GAM.
  dely2 = delt * y2
  d = dt + dely2
  if abs(gam) ge 1d-06 then begin
    xxd = xsm - xd
    rqd = 1d0 / (xxd ^ 2 + xld2)
    rqds = sqrt(rqd)
    h = 0.5d0 * (1d0 + xxd * rqds)
    hs = -hxld2m * rqd * rqds
    gamh = gam * h
    d = d + gamh
    xghs = xsm * gam * hs
    adsl = -d * xghs
  endif
  ; Tail current (terms 0, 1 and their tilt-squared copies 15, 16).
  d2 = d ^ 2
  t = sqrt(zr ^ 2 + d2)
  xsmx = xsm - sx
  rdsq2 = 1d0 / (xsmx ^ 2 + xlw2)
  rdsq = sqrt(rdsq2)
  v = 0.5d0 * (1d0 - xsmx * rdsq)
  dvx = hxlw2m * rdsq * rdsq2
  om = sqrt(sqrt(xsm2 + 16d0) - xsm)
  oms = -om / (om * om + xsm) * 0.5d0
  rdy = 1d0 / (p + q * om)
  omsv = oms * v
  rdy2 = rdy ^ 2
  fyw = 1d0 / (1d0 + y2 * rdy2)
  w = v * fyw
  yfy1 = 2d0 * fyw * y2 * rdy2
  fypr = yfy1 * rdy
  fydy = fypr * fyw
  dwx = dvx * fyw + fydy * q * omsv
  ydwy = -v * yfy1 * fyw
  ddy = dbldel * y
  att = at + t
  s1 = sqrt(att ^ 2 + ro2)
  f5 = 1d0 / s1
  f7 = 1d0 / (s1 + att)
  f1 = f5 * f7
  f3 = f5 ^ 3
  f9 = att * f3
  fs = zr * xzyz - d * y * ddy + adsl
  xdwx = xsm * dwx + ydwy
  rtt = 1d0 / t
  wt = w * rtt
  brrz1 = wt * f1
  brrz2 = wt * f3
  dbxc1 = brrz1 * xzr
  dbxc2 = brrz2 * xzr
  dery[*, 0] = brrz1 * yzr
  dery[*, 1] = brrz2 * yzr
  wtfs = wt * fs
  dbzc1 = w * f5 + xdwx * f7 + wtfs * f1
  dbzc2 = w * f9 + xdwx * f1 + wtfs * f3
  derx[*, 0] = dbxc1 * cps + dbzc1 * sps
  derx[*, 1] = dbxc2 * cps + dbzc2 * sps
  derz[*, 0] = dbzc1 * cps - dbxc1 * sps
  derz[*, 1] = dbzc2 * cps - dbxc2 * sps
  derx[*, 15] = derx[*, 0] * tlt2
  derx[*, 16] = derx[*, 1] * tlt2
  dery[*, 15] = dery[*, 0] * tlt2
  dery[*, 16] = dery[*, 1] * tlt2
  derz[*, 15] = derz[*, 0] * tlt2
  derz[*, 16] = derz[*, 1] * tlt2
  ; Closure currents at Z = +-RT (terms 2 and 3).
  zpl = z + rt
  zmn = z - rt
  rogsm2 = x2 + y2
  spl = sqrt(zpl ^ 2 + rogsm2)
  smn = sqrt(zmn ^ 2 + rogsm2)
  xsxc = x - sxc
  rqc2 = 1d0 / (xsxc ^ 2 + xlwc2)
  rqc = sqrt(rqc2)
  fyc = 1d0 / (1d0 + y2 * rdyc2)
  wc = 0.5d0 * (1d0 - xsxc * rqc) * fyc
  dwcx = hlwc2m * rqc2 * rqc * fyc
  dwcy = drdyc2 * wc * fyc * y
  szrp = 1d0 / (spl + zpl)
  szrm = 1d0 / (smn - zmn)
  xywc = x * dwcx + y * dwcy
  wcsp = wc / spl
  wcsm = wc / smn
  fxyp = wcsp * szrp
  fxym = wcsm * szrm
  fxpl = x * fxyp
  fxmn = -x * fxym
  fypl = y * fxyp
  fymn = -y * fxym
  fzpl = wcsp + xywc * szrp
  fzmn = wcsm + xywc * szrm
  derx[*, 2] = fxpl + fxmn
  derx[*, 3] = (fxpl - fxmn) * sps
  dery[*, 2] = fypl + fymn
  dery[*, 3] = (fypl - fymn) * sps
  derz[*, 2] = fzpl + fzmn
  derz[*, 3] = (fzpl - fzmn) * sps
  ; Magnetopause shielding field (terms 5-14): exponential harmonics in X.
  ex = exp(x / dx)
  ec = ex * cps
  es = ex * sps
  ecz = ec * z
  esz = es * z
  eszy2 = esz * y2
  eszz2 = esz * z2
  ecz2 = ecz * z
  esy = es * y
  derx[*, 5] = ecz
  derx[*, 6] = es
  derx[*, 7] = esy * y
  derx[*, 8] = esz * z
  dery[*, 9] = ecz * y
  dery[*, 10] = esy
  dery[*, 11] = esy * y2
  dery[*, 12] = esy * z2
  derz[*, 13] = ec
  derz[*, 14] = ec * y2
  derz[*, 5] = ecz2 * w1
  derz[*, 9] = ecz2 * w5
  derz[*, 6] = esz * w2
  derz[*, 10] = -esz
  derz[*, 7] = eszy2 * w2
  derz[*, 11] = eszy2 * w6
  derz[*, 8] = eszz2 * w3
  derz[*, 12] = eszz2 * w4
  ; Field = sum over the 17 terms of DER times the amplitudes, formed in
  ; blocks of at most 32 points (see Notes).
  amp = a[0:16]
  if n eq 1 then begin
    ; One point (field-line tracing): the original [3,17] # [17] product.
    field = [derx, dery, derz] # amp
    fx = field[0]
    fy = field[1]
    fz = field[2]
    return
  endif
  fx = dblarr(n)
  fy = dblarr(n)
  fz = dblarr(n)
  for first = 0L, n-1L, 32L do begin
    last = (first+31L) < (n-1L)
    fx[first:last] = derx[first:last, *] # amp
    fy[first:last] = dery[first:last, *] # amp
    fz[first:last] = derz[first:last, *] # amp
  endfor
end

;+
; Procedure:
;     spd_geopack_t89_field
;
; Purpose:
;     External magnetic field of the T89c model at GSM positions.
;
; Calling Sequence:
;     spd_geopack_t89_field, iopt, x, y, z, bx, by, bz, ps=ps
;
; Inputs:
;     iopt: Activity level 1-7 (Kp bins), one value or one per point.
;     x, y, z: GSM position (Earth radii), scalars or n-element arrays.
;
; Outputs:
;     bx, by, bz: External field (nT), one value per point.
;
; Keywords:
;     ps: Dipole tilt (radians), default 0; one value or one per point.
;
; References:
;     Tsyganenko, N. A. (1989), Planet. Space Sci., 37, 5-20.
;
; License:
;     This code is an IDL port of the Python geopack package of Sheng Tian
;     (https://github.com/tsssss/geopack, revision ab7efdc), which implements
;     the Fortran models of N. A. Tsyganenko. Python geopack license:
;
;     MIT License
;
;     Copyright (c) 2018 Sheng Tian
;
;     Permission is hereby granted, free of charge, to any person obtaining a copy
;     of this software and associated documentation files (the "Software"), to deal
;     in the Software without restriction, including without limitation the rights
;     to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
;     copies of the Software, and to permit persons to whom the Software is
;     furnished to do so, subject to the following conditions:
;
;     The above copyright notice and this permission notice shall be included in all
;     copies or substantial portions of the Software.
;
;     THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
;     IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
;     FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
;     AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
;     LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
;     OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
;     SOFTWARE.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_t89_field.pro $
;-

pro spd_geopack_t89_field, iopt, x, y, z, bx, by, bz, ps=ps
  compile_opt idl2
  common spd_geopack_t89_t89c_tables, table_param

  ; IOPT: one activity level for all points, or one per point.
  ; PS: one tilt (radians) for all points, or one per point.
  ; The caller passes only valid rows (finite positions and tilt).
  if n_elements(ps) eq 0 then ps = 0d0
  if n_elements(table_param) eq 0 then $
    table_param = spd_geopack_model_coeff('t89_t89c_param', [30, 7], /zero_based)
  n = n_elements(x)
  if n_elements(iopt) eq 1 then begin
    spd_geopack_t89_t89, table_param[*, iopt[0] - 1], x, y, z, ps, bx, by, bz
    return
  endif
  ; Different activity levels: evaluate each level's points together.
  bx = dblarr(n)
  by = dblarr(n)
  bz = dblarr(n)
  levels = iopt[uniq(iopt, sort(iopt))]
  foreach level, levels do begin
    rows = where(iopt eq level)
    tilt = (n_elements(ps) eq 1) ? ps[0] : ps[rows]
    spd_geopack_t89_t89, table_param[*, level - 1], x[rows], y[rows], z[rows], tilt, fx, fy, fz
    bx[rows] = fx
    by[rows] = fy
    bz[rows] = fz
  endforeach
end
