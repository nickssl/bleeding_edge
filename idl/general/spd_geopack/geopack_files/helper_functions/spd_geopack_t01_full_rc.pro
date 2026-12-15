;+
; Procedure:
;     spd_geopack_t01_loop_pair
;
; Purpose:
;     Common last step of the ring current potentials AP and APPRC: map the
;     stretched coordinates (ALPHA_S, GAMMA_S) back to a point (RHOS, ZS) of
;     the dipole field line and return A1 * APHI1 + A2 * APHI2, where APHIi
;     is the vector potential of a current loop of radius RRCi and
;     half-width DDi. The elliptic integrals of both loops and all elements
;     are computed in one call of spd_geopack_loop_integrals.
;-

function spd_geopack_t01_loop_pair, alpha_s, gamma_s, a1, a2, rrc1, dd1, rrc2, dd2
  compile_opt idl2

  m = n_elements(alpha_s)
  gammas2 = gamma_s ^ 2
  alsqh = alpha_s ^ 2 / 2d0
  f = 64d0 / 27d0 * gammas2 + alsqh ^ 2
  q = (sqrt(f) + alsqh) ^ (1d0 / 3d0)
  g13 = gammas2 ^ (1d0 / 3d0)
  c = q - 4d0 * g13 / (3d0 * q)
  neg = where(c lt 0d0, nneg)
  if nneg gt 0 then c[neg] = 0d0
  g = sqrt(c ^ 2 + 4d0 * g13)
  rs = 4d0 / ((sqrt(2d0 * g - c) + sqrt(c)) * (g + c))
  costs = gamma_s * rs ^ 2
  sints = sqrt(1d0 - costs ^ 2)
  rhos = rs * sints
  zs = rs * costs
  p = (rrc1 + rhos) ^ 2 + zs ^ 2 + dd1 ^ 2
  xk2_1 = 4d0 * rrc1 * rhos / p
  p = (rrc2 + rhos) ^ 2 + zs ^ 2 + dd2 ^ 2
  xk2_2 = 4d0 * rrc2 * rhos / p
  spd_geopack_loop_integrals, 1d0 - [xk2_1, xk2_2], elk, ele
  sqrt_rhos = sqrt(rhos)
  xkrho12 = sqrt(xk2_1) * sqrt_rhos
  aphi1 = ((1d0 - xk2_1 * 0.5d0) * elk[0:m - 1] - ele[0:m - 1]) / xkrho12
  xkrho12 = sqrt(xk2_2) * sqrt_rhos
  aphi2 = ((1d0 - xk2_2 * 0.5d0) * elk[m:*] - ele[m:*]) / xkrho12
  return, a1 * aphi1 + a2 * aphi2
end

;+
; Function:
;     spd_geopack_t01_ring_pot
;
; Purpose:
;     Azimuthal vector potentials of the symmetric ring current (AP of
;     T01_01; KIND 0) and of the partial ring current (APPRC; KIND 1) at
;     arrays of (r, sin theta, cos theta). Both potentials stretch the
;     dipole coordinates (alpha, gamma) with their own fitted terms and
;     then share the same last step (spd_geopack_t01_loop_pair), which is
;     evaluated once for all elements of both kinds, with the constants of
;     each element's kind.
;
; Keywords:
;     storm: Use the storm-time T01_S coefficients of AP.
;-

function spd_geopack_t01_ring_pot, r, sint, cost, kind, storm=storm
  compile_opt idl2
  common spd_geopack_t01_ap_storm_fit, storm_fit
  if keyword_set(storm) then begin
    ; Storm-time T01: different ring radii, widths and deformation amplitudes.
    if n_elements(storm_fit) eq 0 then $
      storm_fit = spd_geopack_model_coeff('t01s_symmetric_potential_fit', 17L, /zero_based)
    c = storm_fit
  endif else c = [-456.5289941d0, 375.9055332d0, 4.27468495d0, 2.439528329d0, 3.367557287d0, $
    3.146382545d0, -0.2291904607d0, 3.74606474d0, 1.508802177d0, 0.5873525737d0, 0.1556236119d0, $
    4.993638842d0, 3.324180497d0, 0.4368407663d0, 0.1855957207d0, 2.969226745d0, 2.243367377d0]
  m = n_elements(r)
  ; Near the axis the potentials are evaluated at sin theta = 0.01 and
  ; scaled by sin theta / 0.01 at the end.
  sint1 = sint
  cost1 = cost
  prox = where(sint1 lt 0.01d0, nprox)
  if nprox gt 0 then begin
    sint1[prox] = 0.01d0
    cost1[prox] = 0.99994999875d0
  endif
  isy = where(kind eq 0, nsy, complement = ipr, ncomplement = npr)
  ; Order of the elements in the shared last step: symmetric ones first.
  if nsy eq m then begin
    r_s = r & s_s = sint1 & c_s = cost1
  endif else if nsy gt 0 then begin
    r_s = r[isy] & s_s = sint1[isy] & c_s = cost1[isy]
  endif
  if npr eq m then begin
    r_p = r & s_p = sint1 & c_p = cost1
  endif else if npr gt 0 then begin
    r_p = r[ipr] & s_p = sint1[ipr] & c_p = cost1[ipr]
  endif
  if nsy gt 0 then begin
    ; AP: stretch alpha by three Gaussian bumps.
    a1 = c[0] & a2 = c[1] & rrc1 = c[2] & dd1 = c[3] & rrc2 = c[4] & dd2 = c[5]
    p1 = c[6] & r1 = c[7] & dr1 = c[8] & dla1 = c[9]
    p2 = c[10] & r2 = c[11] & dr2 = c[12] & dla2 = c[13]
    p3 = c[14] & r3 = c[15] & dr3 = c[16]
    alpha = s_s ^ 2 / r_s
    gamma = c_s / r_s ^ 2
    arg1 = -((r_s - r1) / dr1) ^ 2 - (c_s / dla1) ^ 2
    arg2 = -((r_s - r2) / dr2) ^ 2 - (c_s / dla2) ^ 2
    arg3 = -((r_s - r3) / dr3) ^ 2
    ; exp(arg) only where arg >= -500 (0 elsewhere), as the original.
    ms = n_elements(arg1)
    dexp = spd_geopack_t01_exp500([arg1, arg2, arg3])
    dexp1 = dexp[0:ms - 1]
    dexp2 = dexp[ms:2 * ms - 1]
    dexp3 = dexp[2 * ms:*]
    alpha_sy = alpha * (1d0 + p1 * dexp1 + p2 * dexp2 + p3 * dexp3)
    gamma_sy = gamma
    k_sy = [a1, a2, rrc1, dd1, rrc2, dd2]
  endif
  if npr gt 0 then begin
    ; APPRC: stretch alpha and gamma by the partial ring current terms.
    a1 = -80.11202281d0
    a2 = 12.58246758d0
    rrc1 = 6.560486035d0
    dd1 = 1.930711037d0
    rrc2 = 3.827208119d0
    dd2 = 0.7789990504d0
    p1 = 0.3058309043d0
    alpha1 = 0.1817139853d0
    dal1 = 0.1257532909d0
    beta1 = 3.422509402d0
    dg1 = 0.04742939676d0
    p2 = -4.800458958d0
    alpha2 = -0.02845643596d0
    dal2 = 0.2188114228d0
    beta2 = 2.545944574d0
    dg2 = 0.00813272793d0
    beta3 = 0.35868244d0
    p3 = 103.1601001d0
    alpha3 = -0.00764731187d0
    dal3 = 0.1046487459d0
    beta4 = 2.958863546d0
    dg3 = 0.01172314188d0
    beta5 = 0.4382872938d0
    q0 = 0.0113490815d0
    q1 = 14.51339943d0
    alpha4 = 0.2647095287d0
    dal4 = 0.07091230197d0
    dg4 = 0.01512963586d0
    q2 = 6.861329631d0
    alpha5 = 0.1677400816d0
    dal5 = 0.04433648846d0
    dg5 = 0.05553741389d0
    beta6 = 0.7665599464d0
    beta7 = 0.7277854652d0
    alpha = s_p ^ 2 / r_p
    gamma = c_p / r_p ^ 2
    arg1 = -(gamma / dg1) ^ 2
    arg2 = -((alpha - alpha4) / dal4) ^ 2 - (gamma / dg4) ^ 2
    mp = n_elements(arg1)
    dexp = spd_geopack_t01_exp500([arg1, arg2])
    dexp1 = dexp[0:mp - 1]
    dexp2 = dexp[mp:*]
    alpha_pr = alpha * (1d0 + p1 / (1d0 + ((alpha - alpha1) / dal1) ^ 2) ^ beta1 * dexp1 + p2 * (alpha - $
      alpha2) / (1d0 + ((alpha - alpha2) / dal2) ^ 2) ^ beta2 / (1d0 + (gamma / dg2) ^ 2) ^ beta3 + p3 * $
      (alpha - alpha3) ^ 2 / (1d0 + ((alpha - alpha3) / dal3) ^ 2) ^ beta4 / (1d0 + (gamma / dg3) ^ 2) ^ $
      beta5)
    gamma_pr = gamma * (1d0 + q0 + q1 * (alpha - alpha4) * dexp2 + q2 * (alpha - alpha5) / (1d0 + $
      ((alpha - alpha5) / dal5) ^ 2) ^ beta6 / (1d0 + (gamma / dg5) ^ 2) ^ beta7)
    k_pr = [a1, a2, rrc1, dd1, rrc2, dd2]
  endif
  ; Shared last step with the constants (a1, a2, rrc1, dd1, rrc2, dd2) of
  ; each element's kind.
  if npr eq 0 then begin
    pot = spd_geopack_t01_loop_pair(alpha_sy, gamma_sy, k_sy[0], k_sy[1], k_sy[2], k_sy[3], $
      k_sy[4], k_sy[5])
  endif else if nsy eq 0 then begin
    pot = spd_geopack_t01_loop_pair(alpha_pr, gamma_pr, k_pr[0], k_pr[1], k_pr[2], k_pr[3], $
      k_pr[4], k_pr[5])
  endif else begin
    kk = ([[k_sy], [k_pr]])[*, [replicate(0, nsy), replicate(1, npr)]]
    res = spd_geopack_t01_loop_pair([alpha_sy, alpha_pr], [gamma_sy, gamma_pr], reform(kk[0, *]), $
      reform(kk[1, *]), reform(kk[2, *]), reform(kk[3, *]), reform(kk[4, *]), reform(kk[5, *]))
    pot = dblarr(m)
    pot[isy] = res[0:nsy - 1]
    pot[ipr] = res[nsy:*]
  endelse
  if nprox gt 0 then pot[prox] = pot[prox] * sint[prox] / sint1[prox]
  return, pot
end

;+
; Function:
;     spd_geopack_t01_exp500
;
; Purpose:
;     exp(arg) for the elements with arg >= -500 (or NaN), 0 for the others,
;     without evaluating exp there (as the original IF statements did).
;-

function spd_geopack_t01_exp500, arg
  compile_opt idl2

  keep = where(~(arg lt -500d0), nkeep)
  if nkeep eq n_elements(arg) then return, exp(arg)
  result = dblarr(n_elements(arg))
  if nkeep gt 0 then result[keep] = exp(arg[keep])
  return, result
end

;+
; Procedure:
;     spd_geopack_t01_rc_symm
;
; Purpose:
;     Axisymmetric ring current fields from their vector potentials
;     (RC_SYMM with AP, and PRC_SYMM with APPRC, of T01_01), by centered
;     differences in r and theta (near the axis, sin theta < 0.01, in r
;     only). KIND gives for each point the potential (0 AP, 1 APPRC); all
;     potential values of all points are computed in one call of
;     spd_geopack_t01_ring_pot.
;-

pro spd_geopack_t01_rc_symm, x, y, z, kind, bx, by, bz, storm=storm
  compile_opt idl2

  ds = 0.01d0
  dc = 0.99994999875d0
  d = 0.0001d0
  drd = 5000d0
  n = n_elements(x)
  rho2 = x ^ 2 + y ^ 2
  r2 = rho2 + z ^ 2
  r = sqrt(r2)
  rp = r + d
  rm = r - d
  sint = sqrt(rho2) / r
  cost = z / r
  ; Group A: sin theta < 0.01 (near the axis); group B: all others.
  ia = where(sint lt ds, na, complement = ib, ncomplement = nb)
  if na eq n then begin
    ra = r & rpa = rp & rma = rm & r2a = r2 & za = z & costa = cost & sinta = sint
    xa = x & ya = y & ka = kind
  endif else if na gt 0 then begin
    ra = r[ia] & rpa = rp[ia] & rma = rm[ia] & r2a = r2[ia] & za = z[ia] & costa = cost[ia]
    sinta = sint[ia] & xa = x[ia] & ya = y[ia] & ka = kind[ia]
  endif
  if nb eq n then begin
    rb = r & rpb = rp & rmb = rm & costb = cost & sintb = sint & xb = x & yb = y & kb = kind
  endif else if nb gt 0 then begin
    rb = r[ib] & rpb = rp[ib] & rmb = rm[ib] & costb = cost[ib] & sintb = sint[ib]
    xb = x[ib] & yb = y[ib] & kb = kind[ib]
  endif
  ; Stencil arguments: A: (r, rp, rm) at (ds, dc); B: (r, tp), (r, tm),
  ; (rm, theta), (rp, theta).
  rr = [] & ss = [] & cc = [] & kk = []
  if na gt 0 then begin
    rr = [ra, rpa, rma]
    ss = replicate(ds, 3 * na)
    cc = replicate(dc, 3 * na)
    kk = [ka, ka, ka]
  endif
  if nb gt 0 then begin
    theta = atan(sintb, costb)
    tp = theta + d
    tm = theta - d
    sintp = sin(tp)
    sintm = sin(tm)
    costp = cos(tp)
    costm = cos(tm)
    rr = [rr, rb, rb, rmb, rpb]
    ss = [ss, sintp, sintm, sintb, sintb]
    cc = [cc, costp, costm, costb, costb]
    kk = [kk, kb, kb, kb, kb]
  endif
  pot = spd_geopack_t01_ring_pot(rr, ss, cc, kk, storm=storm)
  if na gt 0 then begin
    a = pot[0:na - 1] / ds
    dardr = (rpa * pot[na:2 * na - 1] - rma * pot[2 * na:3 * na - 1]) * drd
    fxy = za * (2d0 * a - dardr) / (ra * r2a)
    bxa = fxy * xa
    bya = fxy * ya
    bza = (2d0 * a * costa ^ 2 + dardr * sinta ^ 2) / ra
  endif
  if nb gt 0 then begin
    o = 3 * na
    br = (sintp * pot[o:o + nb - 1] - sintm * pot[o + nb:o + 2 * nb - 1]) / (rb * sintb) * drd
    bt = (rmb * pot[o + 2 * nb:o + 3 * nb - 1] - rpb * pot[o + 3 * nb:o + 4 * nb - 1]) / rb * drd
    fxy = (br + bt * costb / sintb) / rb
    bxb = fxy * xb
    byb = fxy * yb
    bzb = br * costb - bt * sintb
  endif
  if na eq n then begin
    bx = bxa & by = bya & bz = bza
  endif else if nb eq n then begin
    bx = bxb & by = byb & bz = bzb
  endif else begin
    bx = dblarr(n) & by = dblarr(n) & bz = dblarr(n)
    bx[ia] = bxa & by[ia] = bya & bz[ia] = bza
    bx[ib] = bxb & by[ib] = byb & bz[ib] = bzb
  endelse
end

;+
; Function:
;     spd_geopack_t01_br_prc_q
;
; Purpose:
;     Evaluate the radial component of the partial ring current quadrupole
;     at arrays of (r, sin theta, cos theta). The transition function FFS
;     of the original (sq1, sq2 -> fa, f, fs) is written out in place, for
;     its four uses at once.
;-

function spd_geopack_t01_br_prc_q, r, sint, cost
  compile_opt idl2

  a1 = -21.2666329d0
  a2 = 32.24527521d0
  a3 = -6.062894078d0
  a4 = 7.515660734d0
  a5 = 233.7341288d0
  a6 = -227.1195714d0
  a7 = 8.483233889d0
  a8 = 16.80642754d0
  a9 = -24.63534184d0
  a10 = 9.067120578d0
  a11 = -1.052686913d0
  a12 = -12.08384538d0
  a13 = 18.61969572d0
  a14 = -12.71686069d0
  a15 = 47017.35679d0
  a16 = -50646.71204d0
  a17 = 7746.058231d0
  a18 = 1.531069371d0
  xk1 = 2.318824273d0
  al1 = 0.1417519429d0
  dal1 = 0.00638801311d0
  b1 = 5.303934488d0
  be1 = 4.213397467d0
  xk2 = 0.7955534018d0
  al2 = 0.1401142771d0
  dal2 = 0.02306094179d0
  b2 = 3.462235072d0
  be2 = 2.56874301d0
  xk3 = 3.477425908d0
  xk4 = 1.92215511d0
  al3 = 0.1485233485d0
  dal3 = 0.02319676273d0
  b3 = 7.830223587d0
  be3 = 8.492933868d0
  al4 = 0.1295221828d0
  dal4 = 0.01753008801d0
  dg1 = 0.01125504083d0
  al5 = 0.1811846095d0
  dal5 = 0.04841237481d0
  dg2 = 0.01981805097d0
  c1 = 6.557801891d0
  c2 = 6.348576071d0
  c3 = 5.744436687d0
  al6 = 0.2265212965d0
  dal6 = 0.1301957209d0
  drm = 0.5654023158d0
  sint2 = sint ^ 2
  cost2 = cost ^ 2
  sc = sint * cost
  alpha = sint2 / r
  gamma = cost / r ^ 2
  ; The four transition functions FFS(alpha, al_i, dal_i), i = 1, 2, 3, 6,
  ; evaluated together on [alpha, alpha, alpha, alpha] (same formulas).
  m = n_elements(alpha)
  arg4 = [alpha, alpha, alpha, alpha]
  off4 = reform(rebin(reform([al1, al2, al3, al6], 1, 4), m, 4), 4 * m)
  da2 = reform(rebin(reform([dal1 ^ 2, dal2 ^ 2, dal3 ^ 2, dal6 ^ 2], 1, 4), m, 4), 4 * m)
  sq1 = sqrt((arg4 + off4) ^ 2 + da2)
  sq2 = sqrt((arg4 - off4) ^ 2 + da2)
  sqs = sq1 + sq2
  f = 2d0 / sqs * arg4
  fs = 0.5d0 * sqs / (sq1 * sq2) * (1d0 - f * f)
  d1 = sc * f[0:m - 1] ^ xk1 / ((r / b1) ^ be1 + 1d0)
  d2 = d1 * cost2
  d3 = sc * fs[m:2 * m - 1] ^ xk2 / ((r / b2) ^ be2 + 1d0)
  d4 = d3 * cost2
  d5 = sc * alpha ^ xk3 * fs[2 * m:3 * m - 1] ^ xk4 / ((r / b3) ^ be3 + 1d0)
  d6 = d5 * cost2
  arga = ((alpha - al4) / dal4) ^ 2 + 1d0
  argg = 1d0 + (gamma / dg1) ^ 2
  d7 = sc / arga / argg
  d8 = d7 / arga
  d9 = d8 / arga
  d10 = d9 / arga
  arga = ((alpha - al5) / dal5) ^ 2 + 1d0
  argg = 1d0 + (gamma / dg2) ^ 2
  d11 = sc / arga / argg
  d12 = d11 / arga
  d13 = d12 / arga
  d14 = d13 / arga
  r4 = r ^ 4
  d15 = sc / (r4 + c1 ^ 4)
  d16 = sc / (r4 + c2 ^ 4) * cost2
  d17 = sc / (r4 + c3 ^ 4) * cost2 ^ 2
  d18 = sc * fs[3 * m:*] / (1d0 + ((r - 1.2d0) / drm) ^ 2)
  ; a1*d1 + a2*d2 + ... + a18*d18, added from left to right: TOTAL along
  ; the term dimension adds in the same order (starting from +0, which
  ; cannot change the sum: consecutive terms a1*d1, a2*d2 have opposite
  ; signs, so the sum is never -0).
  br_prc_q = total(rebin(reform([a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, $
    a16, a17, a18], 1, 18), m, 18) * [[d1], [d2], [d3], [d4], [d5], [d6], [d7], [d8], [d9], [d10], $
    [d11], [d12], [d13], [d14], [d15], [d16], [d17], [d18]], 2, /double)
  return, br_prc_q
end

;+
; Function:
;     spd_geopack_t01_bt_prc_q
;
; Purpose:
;     Evaluate the polar component of the partial ring current quadrupole at
;     arrays of (r, sin theta, cos theta), with FFS written out in place
;     (its four uses evaluated at once).
;-

function spd_geopack_t01_bt_prc_q, r, sint, cost
  compile_opt idl2

  a1 = 12.74640393d0
  a2 = -7.516393516d0
  a3 = -5.476233865d0
  a4 = 3.212704645d0
  a5 = -59.10926169d0
  a6 = 46.62198189d0
  a7 = -0.01644280062d0
  a8 = 0.1234229112d0
  a9 = -0.08579198697d0
  a10 = 0.01321366966d0
  a11 = 0.8970494003d0
  a12 = 9.136186247d0
  a13 = -38.19301215d0
  a14 = 21.73775846d0
  a15 = -410.0783424d0
  a16 = -69.9083269d0
  a17 = -848.854344d0
  xk1 = 1.243288286d0
  al1 = 0.207172136d0
  dal1 = 0.05030555417d0
  b1 = 7.471332374d0
  be1 = 3.180533613d0
  xk2 = 1.376743507d0
  al2 = 0.1568504222d0
  dal2 = 0.02092910682d0
  be2 = 1.985148197d0
  xk3 = 0.315713994d0
  xk4 = 1.056309517d0
  al3 = 0.1701395257d0
  dal3 = 0.101987007d0
  b3 = 6.293740981d0
  be3 = 5.671824276d0
  al4 = 0.1280772299d0
  dal4 = 0.02189060799d0
  dg1 = 0.0104069608d0
  al5 = 0.1648265607d0
  dal5 = 0.04701592613d0
  dg2 = 0.01526400086d0
  c1 = 12.88384229d0
  c2 = 3.361775101d0
  c3 = 23.44173897d0
  sint2 = sint ^ 2
  cost2 = cost ^ 2
  alpha = sint2 / r
  gamma = cost / r ^ 2
  ; The transition functions FFS(alpha, al_i, dal_i), i = 1, 2, 3, and
  ; FFS(gamma, 0, dg1), evaluated together (same formulas).
  m = n_elements(alpha)
  arg4 = [alpha, alpha, alpha, gamma]
  off4 = reform(rebin(reform([al1, al2, al3, 0d0], 1, 4), m, 4), 4 * m)
  da2 = reform(rebin(reform([dal1 ^ 2, dal2 ^ 2, dal3 ^ 2, dg1 ^ 2], 1, 4), m, 4), 4 * m)
  sq1 = sqrt((arg4 + off4) ^ 2 + da2)
  sq2 = sqrt((arg4 - off4) ^ 2 + da2)
  sqs = sq1 + sq2
  fa = 2d0 / sqs
  f = fa * arg4
  fs = 0.5d0 * sqs / (sq1 * sq2) * (1d0 - f * f)
  d1 = f[0:m - 1] ^ xk1 / ((r / b1) ^ be1 + 1d0)
  d2 = d1 * cost2
  d3 = fa[m:2 * m - 1] ^ xk2 / r ^ be2
  d4 = d3 * cost2
  d5 = fs[2 * m:3 * m - 1] ^ xk3 * alpha ^ xk4 / ((r / b3) ^ be3 + 1d0)
  d6 = d5 * cost2
  fs = fs[3 * m:*]
  fcc = 1d0 + ((alpha - al4) / dal4) ^ 2
  d7 = 1d0 / fcc * fs
  d8 = d7 / fcc
  d9 = d8 / fcc
  d10 = d9 / fcc
  arg = 1d0 + ((alpha - al5) / dal5) ^ 2
  d11 = 1d0 / arg / (1d0 + (gamma / dg2) ^ 2)
  d12 = d11 / arg
  d13 = d12 / arg
  d14 = d13 / arg
  r4 = r ^ 4
  d15 = 1d0 / (r4 + c1 ^ 2)
  d16 = cost2 / (r4 + c2 ^ 2)
  d17 = cost2 ^ 2 / (r4 + c3 ^ 2)
  ; a1*d1 + ... + a17*d17 from left to right, as TOTAL along the term
  ; dimension (see spd_geopack_t01_br_prc_q).
  bt_prc_q = total(rebin(reform([a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, $
    a16, a17], 1, 17), m, 17) * [[d1], [d2], [d3], [d4], [d5], [d6], [d7], [d8], [d9], [d10], [d11], $
    [d12], [d13], [d14], [d15], [d16], [d17]], 2, /double)
  return, bt_prc_q
end

;+
; Procedure:
;     spd_geopack_t01_prc_quad
;
; Purpose:
;     Calculate the quadrupole contribution of the partial ring current.
;     Away from the axis (sin theta > 0.01, group A) the local polar
;     geometry is used; near it (group B) the components are evaluated at
;     sin theta = 0.01. Both groups need BR_PRC_Q at (r, rp, rm) and
;     BT_PRC_Q at (theta, theta+d, theta-d), all computed in one call each.
;-

pro spd_geopack_t01_prc_quad, x, y, z, bx, by, bz
  compile_opt idl2

  d = 0.0001d0
  dd = 0.0002d0
  ds = 0.01d0
  dc = 0.99994999875d0
  n = n_elements(x)
  rho2 = x ^ 2 + y ^ 2
  r = sqrt(rho2 + z ^ 2)
  rho = sqrt(rho2)
  ; Use the local polar geometry for the radial and polar components.
  sint = rho / r
  cost = z / r
  rp = r + d
  rm = r - d
  ; Sine and cosine of the evaluation colatitude: the point's own (A) or
  ; 0.01 with the sign of z (B).
  if n eq 1 then begin
    far = sint gt ds
    if far then begin
      st = sint & ct = cost
    endif else begin
      st = ds
      ct = dc
      if z lt 0d0 then ct = -dc
    endelse
    ia = far ? 0 : -1
    na = far ? 1 : 0
    nb = 1 - na
  endif else begin
    ia = where(sint gt ds, na, complement = ib, ncomplement = nb)
    st = sint
    ct = cost
    if nb gt 0 then begin
      st[ib] = ds
      ctb = replicate(dc, nb)
      neg = where(z[ib] lt 0d0, nneg)
      if nneg gt 0 then ctb[neg] = -dc
      ct[ib] = ctb
    endif
  endelse
  theta = atan(st, ct)
  tp = theta + d
  tm = theta - d
  sintp = sin(tp)
  costp = cos(tp)
  sintm = sin(tm)
  costm = cos(tm)
  brs = spd_geopack_t01_br_prc_q([r, rp, rm], [st, st, st], [ct, ct, ct])
  bts = spd_geopack_t01_bt_prc_q([r, r, r], [st, sintp, sintm], [ct, costp, costm])
  br = brs[0:n - 1]
  bt = bts[0:n - 1]
  dbrr = (brs[n:2 * n - 1] - brs[2 * n:*]) / dd
  dbtt = (bts[n:2 * n - 1] - bts[2 * n:*]) / dd
  if n eq 1 then begin
    br = br[0] & bt = bt[0] & dbrr = dbrr[0] & dbtt = dbtt[0]
    if na eq 1 then begin
      cphi = x / rho
      sphi = y / rho
      bx = sint * (br + (br + r * dbrr + dbtt) * sphi ^ 2) + cost * bt
      by = -sint * sphi * cphi * (br + r * dbrr + dbtt)
      bz = (br * cost - bt * sint) * cphi
    endif else begin
      fcxy = r * dbrr + dbtt
      bx = (br * (x ^ 2 + 2d0 * y ^ 2) + fcxy * y ^ 2) / (r * st) ^ 2 + bt * cost
      by = -(br + fcxy) * x * y / (r * st) ^ 2
      bz = (br * cost / st - bt) * x / r
    endelse
    return
  endif
  bx = dblarr(n) & by = dblarr(n) & bz = dblarr(n)
  if na gt 0 then begin
    xa = x[ia] & ya = y[ia] & rhoa = rho[ia] & sinta = sint[ia] & costa = cost[ia]
    bra = br[ia] & bta = bt[ia] & dbrra = dbrr[ia] & dbtta = dbtt[ia] & ra = r[ia]
    cphi = xa / rhoa
    sphi = ya / rhoa
    bx[ia] = sinta * (bra + (bra + ra * dbrra + dbtta) * sphi ^ 2) + costa * bta
    by[ia] = -sinta * sphi * cphi * (bra + ra * dbrra + dbtta)
    bz[ia] = (bra * costa - bta * sinta) * cphi
  endif
  if nb gt 0 then begin
    xb = x[ib] & yb = y[ib] & stb = st[ib] & costb = cost[ib] & rb = r[ib]
    brb = br[ib] & btb = bt[ib]
    fcxy = rb * dbrr[ib] + dbtt[ib]
    bx[ib] = (brb * (xb ^ 2 + 2d0 * yb ^ 2) + fcxy * yb ^ 2) / (rb * stb) ^ 2 + btb * costb
    by[ib] = -(brb + fcxy) * xb * yb / (rb * stb) ^ 2
    bz[ib] = (brb * costb / stb - btb) * xb / rb
  endif
end

;+
; Procedure:
;     spd_geopack_t01_src_prc
;
; Purpose:
;     Rotate, scale and sum the symmetric and partial ring current fields.
;-

pro spd_geopack_t01_src_prc, iopr, sc_sy, sc_pr, phi, ps, x, y, z, bxsrc, bysrc, bzsrc, bxprc, $
  byprc, bzprc, storm=storm
  compile_opt idl2

  cps = cos(ps)
  sps = sin(ps)
  xt = x * cps - z * sps
  zt = z * cps + x * sps
  xts = xt / sc_sy
  yts = y / sc_sy
  zts = zt / sc_sy
  xta = xt / sc_pr
  yta = y / sc_pr
  zta = zt / sc_pr
  bxs = 0d0
  bys = 0d0
  bzs = 0d0
  bxa_s = 0d0
  bya_s = 0d0
  bza_s = 0d0
  bxa_qr = 0d0
  bya_qr = 0d0
  bza_q = 0d0
  ; Symmetric (RC_SYMM, potential AP) and partial (PRC_SYMM, APPRC)
  ; axisymmetric fields, computed together for both point sets.
  do_sy = iopr le 1d0
  do_pr = iopr eq 0d0 or iopr eq 2d0
  n = n_elements(x)
  if do_sy and do_pr then begin
    spd_geopack_t01_rc_symm, [xts, xta], [yts, yta], [zts, zta], [replicate(0b, n), replicate(1b, n)], $
      bx2, by2, bz2, storm=storm
    if n eq 1 then begin
      bxs = bx2[0] & bys = by2[0] & bzs = bz2[0]
      bxa_s = bx2[1] & bya_s = by2[1] & bza_s = bz2[1]
    endif else begin
      bxs = bx2[0:n - 1] & bys = by2[0:n - 1] & bzs = bz2[0:n - 1]
      bxa_s = bx2[n:*] & bya_s = by2[n:*] & bza_s = bz2[n:*]
    endelse
  endif else if do_sy then begin
    spd_geopack_t01_rc_symm, [xts], [yts], [zts], replicate(0b, n), bxs, bys, bzs, storm=storm
    if n eq 1 then begin
      bxs = bxs[0] & bys = bys[0] & bzs = bzs[0]
    endif
  endif else if do_pr then begin
    spd_geopack_t01_rc_symm, [xta], [yta], [zta], replicate(1b, n), bxa_s, bya_s, bza_s
    if n eq 1 then begin
      bxa_s = bxa_s[0] & bya_s = bya_s[0] & bza_s = bza_s[0]
    endif
  endif
  cp = cos(phi)
  sp = sin(phi)
  xr = xta * cp - yta * sp
  yr = xta * sp + yta * cp
  if do_pr then begin
    spd_geopack_t01_prc_quad, xr, yr, zta, bxa_qr, bya_qr, bza_q
  endif
  bxa_q = bxa_qr * cp + bya_qr * sp
  bya_q = -bxa_qr * sp + bya_qr * cp
  bxp = bxa_s + bxa_q
  byp = bya_s + bya_q
  bzp = bza_s + bza_q
  bxsrc = bxs * cps + bzs * sps
  bysrc = bys
  bzsrc = bzs * cps - bxs * sps
  bxprc = bxp * cps + bzp * sps
  byprc = byp
  bzprc = bzp * cps - bxp * sps
end

;+
; Procedure:
;     spd_geopack_t01_full_rc
;
; Purpose:
;     Symmetric and partial ring current fields with their shielding fields
;     (FULL_RC of T01_01), shared by T01, T01_S and TS04.
;
; Calling Sequence:
;     spd_geopack_t01_full_rc, iopr, ps, x, y, z, sc_sy, sc_pr, phi, bxsrc, bysrc, bzsrc, $
;       bxprc, byprc, bzprc [, /storm]
;
; Inputs:
;     iopr: 0 both ring currents, 1 symmetric only, 2 partial only.
;     ps: Dipole tilt (radians), scalar or one value per point.
;     x, y, z: Position(s) (scaled GSM); scalars or n-element arrays.
;     sc_sy, sc_pr: Scale factors of the symmetric and partial ring
;         currents; phi: azimuthal rotation of the partial ring current
;         (each a scalar or one value per point).
;
; Outputs:
;     bxsrc, bysrc, bzsrc: Symmetric ring current field with its shielding.
;     bxprc, byprc, bzprc: Partial ring current field with its shielding.
;     Scalars for one point or n-element arrays.
;
; Notes:
;     The ring fields come from azimuthal vector potentials (AP, APPRC) and
;     a quadrupole (BR_PRC_Q, BT_PRC_Q), differentiated by centered
;     differences. This version evaluates all difference stencil points of
;     all points, for both potentials, in one call (with one call of the
;     elliptic integral helper), each quadrupole component in one call, and
;     both shielding fields in one call (or takes them from BIRK_TOT, see
;     RC_BX). Points near the axis use the same separate formulas as before
;     (selected with WHERE). Per-element formulas are those of the original
;     scalar code and sums keep their order, so results are bitwise
;     identical.
;
; Keywords:
;     storm: Use the storm-time symmetric ring current potential and
;         shielding coefficients of T01_S.
;     rc_bx, rc_by, rc_bz: (IOPR = 0 only) unscaled shielding sums of the
;         symmetric and partial ring currents ([n, 2]) computed beforehand
;         (spd_geopack_t01_birk_tot, RC_X_SC = [sc_sy - 1, sc_pr - 1]);
;         they are then not computed here.
;
; License:
;     IDL port of the T01 module of the Python geopack package of Sheng Tian
;     (MIT License, Copyright (c) 2018 Sheng Tian; full notice in
;     spd_geopack_t01_field.pro).
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_t01_full_rc.pro $
;-

pro spd_geopack_t01_full_rc, iopr, ps, x, y, z, sc_sy, sc_pr, phi, bxsrc, bysrc, bzsrc, bxprc, $
  byprc, bzprc, storm=storm, rc_bx=rc_bx, rc_by=rc_by, rc_bz=rc_bz
  compile_opt idl2
  common spd_geopack_t01_full_rc_tables, table_c_pr, table_c_sy, table_c_sy_storm, shl_both, $
    shl_sy, shl_pr, shl_both_storm, shl_sy_storm

  if n_elements(table_c_sy) eq 0 || n_elements(table_c_sy_storm) eq 0 || n_elements(table_c_pr) eq 0 $
    || n_elements(shl_sy_storm) eq 0 then begin
    ; Publish the three tables together, so a failed read can be retried.
    sy = spd_geopack_model_coeff('t01_full_rc_c_sy', 86, /zero_based)
    sy_storm = spd_geopack_model_coeff('t01s_full_rc_s_c_sy', 86, /zero_based)
    pr = spd_geopack_model_coeff('t01_full_rc_c_pr', 86, /zero_based)
    ; Shielding constants of (symmetric, partial), symmetric only and
    ; partial only, for the quiet and the storm-time symmetric tables.
    resolve_routine, 'spd_geopack_t01_birk_shl', /no_recompile
    s_both = spd_geopack_t01_shl_prep([[sy], [pr]])
    s_sy = spd_geopack_t01_shl_prep(sy)
    s_pr = spd_geopack_t01_shl_prep(pr)
    s_both_storm = spd_geopack_t01_shl_prep([[sy_storm], [pr]])
    s_sy_storm = spd_geopack_t01_shl_prep(sy_storm)
    table_c_sy = sy
    table_c_sy_storm = sy_storm
    table_c_pr = pr
    shl_both = s_both & shl_sy = s_sy & shl_pr = s_pr
    shl_both_storm = s_both_storm & shl_sy_storm = s_sy_storm
  endif
  storm_set = keyword_set(storm)
  spd_geopack_t01_src_prc, iopr, sc_sy, sc_pr, phi, ps, x, y, z, hxsrc, $
    hysrc, hzsrc, hxprc, hyprc, hzprc, storm=storm
  ; The fitted shielding amplitudes depend on the source scale; each
  ; shielding field is scaled by (1 + x_sc)^3 (RC_SHIELD).
  n = n_elements(x)
  x_sc_sy = sc_sy - 1d0
  x_sc_pr = sc_pr - 1d0
  fsx = 0d0
  fsy = 0d0
  fsz = 0d0
  fpx = 0d0
  fpy = 0d0
  fpz = 0d0
  do_sy = iopr eq 0d0 or iopr eq 1d0
  do_pr = iopr eq 0d0 or iopr eq 2d0
  if n_elements(rc_bx) gt 0 then begin
    ; Unscaled shielding sums already computed (with the Birkeland ones).
    if ~(do_sy and do_pr) then message, 'RC_BX needs IOPR = 0.'
    bx = rc_bx
    by = rc_by
    bz = rc_bz
  endif
  if do_sy and do_pr then begin
    if n_elements(rc_bx) gt 0 then begin
      ; (BX, BY, BZ given.)
    endif else if n gt 1 and (n_elements(x_sc_sy) gt 1 or n_elements(x_sc_pr) gt 1) then begin
      x_sc = dblarr(n, 2)
      x_sc[*, 0] = x_sc_sy
      x_sc[*, 1] = x_sc_pr
    endif else x_sc = [x_sc_sy[0], x_sc_pr[0]]
    if n_elements(rc_bx) eq 0 then begin
      if storm_set then spd_geopack_t01_birk_shl, shl_both_storm, ps, x_sc, x, y, z, bx, by, bz $
      else spd_geopack_t01_birk_shl, shl_both, ps, x_sc, x, y, z, bx, by, bz
    endif
    scale = (1d0 + x_sc_sy) ^ 3
    if n eq 1 then begin
      fsx = bx[0] * scale & fsy = by[0] * scale & fsz = bz[0] * scale
    endif else begin
      fsx = bx[*, 0] * scale & fsy = by[*, 0] * scale & fsz = bz[*, 0] * scale
    endelse
    scale = (1d0 + x_sc_pr) ^ 3
    if n eq 1 then begin
      fpx = bx[1] * scale & fpy = by[1] * scale & fpz = bz[1] * scale
    endif else begin
      fpx = bx[*, 1] * scale & fpy = by[*, 1] * scale & fpz = bz[*, 1] * scale
    endelse
  endif else if do_sy then begin
    x_sc = (n gt 1 and n_elements(x_sc_sy) gt 1) ? reform(x_sc_sy, n, 1) : [x_sc_sy[0]]
    if storm_set then spd_geopack_t01_birk_shl, shl_sy_storm, ps, x_sc, x, y, z, bx, by, bz $
    else spd_geopack_t01_birk_shl, shl_sy, ps, x_sc, x, y, z, bx, by, bz
    scale = (1d0 + x_sc_sy) ^ 3
    if n eq 1 then begin
      fsx = bx[0] * scale & fsy = by[0] * scale & fsz = bz[0] * scale
    endif else begin
      fsx = bx[*, 0] * scale & fsy = by[*, 0] * scale & fsz = bz[*, 0] * scale
    endelse
  endif else if do_pr then begin
    x_sc = (n gt 1 and n_elements(x_sc_pr) gt 1) ? reform(x_sc_pr, n, 1) : [x_sc_pr[0]]
    spd_geopack_t01_birk_shl, shl_pr, ps, x_sc, x, y, z, bx, by, bz
    scale = (1d0 + x_sc_pr) ^ 3
    if n eq 1 then begin
      fpx = bx[0] * scale & fpy = by[0] * scale & fpz = bz[0] * scale
    endif else begin
      fpx = bx[*, 0] * scale & fpy = by[*, 0] * scale & fpz = bz[*, 0] * scale
    endelse
  endif
  bxsrc = hxsrc + fsx
  bysrc = hysrc + fsy
  bzsrc = hzsrc + fsz
  bxprc = hxprc + fpx
  byprc = hyprc + fpy
  bzprc = hzprc + fpz
end
