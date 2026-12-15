; T96 (T96_01) external magnetic field model: internal routines.
;
; Implementation notes (performance version)
; ------------------------------------------
; Every routine in this file evaluates its current system for one point or
; for many points at once, and gives, for every point, bit for bit the value
; of the original one-point port (same operations in the same order; only
; element-wise IDL arithmetic and functions are vectorized, which are exact).
;
; Shape conventions used throughout:
;   * Per-point quantities are true scalars when one point is evaluated and
;     n-element vectors otherwise. Quantities shared by all points (for
;     example the tilt when PS is a scalar) are always true scalars.
;   * When the n = 1 path evaluates many sources at once (dipoles, loops,
;     harmonics) the source constants are [1,k] rows, and scalar * row gives a
;     [1,k] row. For n > 1 either the loop over the sources is kept (with
;     n-vector arithmetic), or per-point vectors and constant rows are
;     expanded to [n,k] with REBIN(/SAMPLE) (exact copies).
;   * Sums over sources keep the original order. TOTAL adds from 0 in
;     element order (checked to be bitwise equal to the sequential loop
;     "s = 0 & s = s + t[i]", also along a dimension), so it replaces such
;     loops; explicit sums "t1 + t2 + ..." that do not start from 0 are kept
;     explicit, so that even the sign of an exact zero is unchanged.
;   * The region 1 basis fields are combined with the fitted amplitudes by
;     IDL's matrix product d # c, which is not a sequential sum. The original
;     evaluates it for one [3,k] matrix per point; it is reproduced exactly by
;     applying # to row blocks of 12 rows (4 points); see
;     spd_geopack_t96_matvec.
;   * Branches on the position become WHERE masks: both alternatives are
;     computed and the selected one is stored per point, or the routine is
;     called for the subset of points that takes that branch. For one point
;     the main routine, BIRK1TOT_02 and R2_BIRK take the original IF
;     branches directly.
;   * All coefficient tables and the constants derived only from them are
;     read and computed once (spd_geopack_t96_init) and kept in common
;     blocks, one per group of routines (reading a common variable avoids
;     the copy made by reading a structure field).
;   * Small helpers are merged where the call or the temporary arrays cost
;     more than the arithmetic: the five Cartesian shields are one
;     evaluation, the ring current and the two tail modes are one routine
;     (spd_geopack_t96_tailrc96), all 11 loops of R2OUTER are one CIRCLE
;     call, the elliptic integrals of spd_geopack_loop_integrals are written
;     out in CIRCLE, and XKSI is computed once for R2_BIRK and R2SHEET.

;+
; Procedure:
;     spd_geopack_t96_init
;
; Purpose:
;     Read the T96 coefficient tables once (through spd_geopack_model_coeff)
;     and precompute every quantity that depends only on them. They are
;     collected in the structure CC (common block spd_geopack_t96_cache,
;     which also marks the cache as filled) and copied into the common
;     blocks spd_geopack_t96_c_* that the routines read.
;-

pro spd_geopack_t96_init
  compile_opt idl2, hidden
  common spd_geopack_t96_cache, cc
  common spd_geopack_t96_c_birk1, b1_c1, b1_c2, b1_dtetdn, b1_q, b1_tnoonn, b1_tnoons, cd_dx, $
    cd_ix5, cd_ix9, cd_m1row, cd_mrow, cd_xd9, cd_xd9row, cd_yd9, cd_yd9row, cd_zd5, cd_zd5row, $
    cd_zd9, cd_zd9row, dl_c, dl_crow, dl_nz, dl_r, dl_rrow, dl_sx, dl_sxrow, dl_yd, dl_ydrow, $
    dl_zero, dl_zi, idx12, idx5, o1_c, o1_r, o2_c, o2_r, o_cal, o_rl3, o_sal, o_xc0, o_xc1, cd_g9, $
    cd_g5, cd_s92, cd_s93, cd_s94, cd_s52, cd_ih1, cd_ones74
  common spd_geopack_t96_c_birk2, ax_neg, ax_pos, ay_neg, ay_pos, az_neg, az_pos, gx, gy, p6x, p6y, $
    p6z, p7x, p7x3, p7y, p7y3, p7z, p7z3, p8x, p8x4, p8y, p8y4, p8z, p8z4, pnx, pny, pnz, r2_t1, $
    r2_t2, r2_t3, r2_t4, ri_cp, ri_ct, ri_pl, ri_pn, ri_rl, ri_sp, ri_st, ro_calrow, ro_cp, ro_ct, $
    ro_pl, ro_pn, ro_rl, ro_salrow, ro_sp, ro_st, sx0, sx1, sx2, sx3, sy0, sy1, sy2, sy3, sz0, sz1, $
    sz2, sz3
  common spd_geopack_t96_c_dipshld, ds_div, ds_w
  common spd_geopack_t96_c_intercon, ic_a, ic_arow, ic_rp, ic_rprow, ic_rr, ic_rrrow, ic_sqpr, $
    ic_sqprrow
  common spd_geopack_t96_c_main, t96a
  common spd_geopack_t96_c_shield, sh_g0a0, sh_g0a1, sh_g1a0, sh_g1a1, sh_g2a0, sh_g2a1, sh_g3a0, $
    sh_g3a1, sh_kx, sh_ky, sh_kz0, sh_kz1, sh_n0, sh_n1, sh_n2, sh_n3, sh_ncol, sh_nf0, sh_nkz0
  common spd_geopack_t96_c_tail, rc_beta, rc_f, rd_brow, rd_frow, t87_w, td_beta, td_f, tr_c1, $
    tr_rpsfac

  if n_elements(cc) ne 0 then return

  ; --- Amplitudes of the T96_01 current systems.
  t96a = spd_geopack_model_coeff('t96_t96_01_a', 9, /zero_based)

  ; --- Cartesian shielding harmonics. Five tables shield, in order: the ring
  ; current (ARC), the two tail modes (ATAIL2, ATAIL3), region 1 (BIRK1SHLD)
  ; and region 2 (BIRK2SHL). Each table has two symmetry families of
  ; order^2 (9, 16 or 4) harmonics. All harmonics are evaluated together in
  ; 160 columns: segment s = table + 5*family occupies the 16 columns
  ; 16*s .. 16*s+15, its harmonics first and then zero padding (all
  ; constants 0, so the padding terms are exactly +-0 and do not change a
  ; sum). One TOTAL over the 16 rows of each segment then gives the ten
  ; sums in the original order. The tables 0..2 (whose tilt cosine is
  ; sqrt(1 - sin^2)) and 3..4 (cos(ps)) form contiguous column groups.
  names = ['t96_tailrc96_arc', 't96_tailrc96_atail2', 't96_tailrc96_atail3', $
    't96_birk1shld_a', 't96_birk2shl_a']
  sizes = [48, 48, 48, 80, 24]
  orders = [3L, 3L, 3L, 4L, 2L]
  tabs = list()
  for t = 0, 4 do tabs.add, spd_geopack_model_coeff(names[t], sizes[t], /zero_based)
  ncol = 160L
  ky = dblarr(ncol) & kz = dblarr(ncol) & kx = dblarr(ncol) & a0 = dblarr(ncol) & a1 = dblarr(ncol)
  for family = 0, 1 do begin
    for t = 0, 4 do begin
      a = tabs[t]
      order = orders[t]
      mode = lindgen(order * order)
      scales = 4L * order * order
      offset = scales + 2L * family * order
      kyt = 1d0 / a[offset + mode / order]
      kzt = 1d0 / a[offset + order + mode mod order]
      kxt = sqrt(kyt ^ 2 + kzt ^ 2)
      j = 2L * (mode + family * order * order)
      c0 = 16L * (t + 5L * family)
      c1 = c0 + order * order - 1
      ky[c0:c1] = kyt & kz[c0:c1] = kzt & kx[c0:c1] = kxt
      a0[c0:c1] = a[j] & a1[c0:c1] = a[j + 1]
    endfor
  endfor
  ; Column groups: family 0 / tables 0-2, family 0 / tables 3-4, family 1 /
  ; tables 0-2, family 1 / tables 3-4.
  g0 = [0L, 47L]
  g1 = [48L, 79L]
  g2 = [80L, 127L]
  g3 = [128L, 159L]
  nf0 = 80L

  ; --- Ring current (RINGCURR96) and tail disk (TAILDISK) source tables.
  rc_f = spd_geopack_model_coeff('t96_ringcurr96_f', 2, /zero_based)
  rc_beta = spd_geopack_model_coeff('t96_ringcurr96_beta', 2, /zero_based)
  td_f = spd_geopack_model_coeff('t96_taildisk_f', 4, /zero_based)
  td_beta = spd_geopack_model_coeff('t96_taildisk_beta', 4, /zero_based)

  ; --- TAILRC96 hinging constants (RH = 9, DR = 4).
  rh = 9d0
  dr = 4d0
  dr2 = dr * dr
  c11 = sqrt((1d0 + rh) ^ 2 + dr2)
  c12 = sqrt((1d0 - rh) ^ 2 + dr2)
  tr_c1 = c11 - c12
  tr_rpsfac = 0.5d0 * (c11 + c12)

  ; --- Interconnection field (INTERCON): 3 x 3 harmonics, flattened in the
  ; original loop order l = 3*i + k.
  ica = spd_geopack_model_coeff('t96_intercon_a', 15, /zero_based)
  p = ica[9:11]
  r = ica[12:14]
  rp = 1d0 / p
  rr = 1d0 / r
  ic_rp = dblarr(9) & ic_rr = dblarr(9) & ic_sqpr = dblarr(9)
  for i = 0, 2 do for k = 0, 2 do begin
    ic_rp[3 * i + k] = rp[i]
    ic_rr[3 * i + k] = rr[k]
    ic_sqpr[3 * i + k] = sqrt(rp[i] ^ 2 + rr[k] ^ 2)
  endfor

  ; --- Dipole shielding (DIPSHLD): CYLHARM (A1) and CYLHAR1 (A2), six
  ; harmonics each, evaluated together as twelve columns.
  ds_a1 = spd_geopack_model_coeff('t96_dipshld_a1', 12, /zero_based)
  ds_a2 = spd_geopack_model_coeff('t96_dipshld_a2', 12, /zero_based)

  ; --- Region 1 (BIRK1TOT_02) tables and geometry.
  b1_c1 = spd_geopack_model_coeff('t96_birk1tot_02_c1', 26, /zero_based)
  b1_c2 = spd_geopack_model_coeff('t96_birk1tot_02_c2', 79, /zero_based)
  xx1 = spd_geopack_model_coeff('t96_birk1tot_02_cv_coord11_0', 12, /zero_based)
  yy1 = spd_geopack_model_coeff('t96_birk1tot_02_cv_coord11_1', 12, /zero_based)
  xx2 = spd_geopack_model_coeff('t96_birk1tot_02_cv_coord21_0', 14, /zero_based)
  yy2 = spd_geopack_model_coeff('t96_birk1tot_02_cv_coord21_1', 14, /zero_based)
  zz2 = spd_geopack_model_coeff('t96_birk1tot_02_cv_coord21_2', 14, /zero_based)
  tilt = 1.00891d0
  xcentre = [2.28397d0, -5.60831d0]
  radius = [1.86106d0, 7.83281d0]
  dipx = 1.12541d0
  dipy = 0.945719d0
  cd_dx = -0.16d0
  scalein = 0.08d0
  scaleout = 0.4d0
  ; Tilt-hinging factor of the region 1 sources: spsas = sps / r * c / q.
  b1_q = sqrt((rh + 1d0) ^ 2 + dr2) - sqrt((rh - 1d0) ^ 2 + dr2)
  ; DIPLOOP1: 12 dipole pairs (source position and its hinging factors).
  dl_sx = xx1 * dipx
  dl_yd = yy1 * dipy
  dl_r = sqrt(dl_sx * dl_sx + dl_yd * dl_yd)
  dl_c = sqrt((dl_r + rh) ^ 2 + dr2) - sqrt((dl_r - rh) ^ 2 + dr2)
  ; The mirror dipole is omitted where |yd| <= 1e-10.
  dl_zero = abs(dl_yd) le 1d-10
  dl_zi = where(dl_zero, dl_nz)
  ; DIPLOOP1: the crossed loop pair (24) and the single loop (25).
  o1_r = sqrt((xcentre[0] + radius[0]) ^ 2)
  o1_c = sqrt((o1_r + rh) ^ 2 + dr2) - sqrt((o1_r - rh) ^ 2 + dr2)
  o2_r = sqrt((radius[1] - xcentre[1]) ^ 2)
  o2_c = sqrt((o2_r + rh) ^ 2 + dr2) - sqrt((o2_r - rh) ^ 2 + dr2)
  ; CONDIP1: 9 dipole quadruplets and 5 dipole pairs.
  scale9 = replicate(scaleout, 9)
  scale9[[2, 4, 5]] = scalein
  cd_xd9 = xx2[0:8] * scale9
  cd_yd9 = yy2[0:8] * scale9
  cd_zd9 = zz2[0:8]
  cd_zd5 = zz2[9:13]
  ; CONDIP1 for one point: all 46 dipoles in one array of 46 columns (q = 9j + i
  ; for quadruplet member j of dipole i, 36 + 5j + i for pair member j), and
  ; gather indices into the concatenated tensor components [bxx, byx, bzx,
  ; byy, bzy, bzz] (component c of dipole q at c*46 + q). The basis columns
  ; 5..58 are e = type + 3i + 27*half (type 0: IX, 1: IY, 2: IZ; half 1: the
  ; columns +27), 59..78 are e = type + 2i + 10*half (type 0: IX, 1: IZ).
  ; For each of the three summed quantities (kind 0: the x-like component,
  ; 1: the z-like component, 2: BY) the original adds the members with the
  ; signs below; the sum is formed member by member in the same order.
  kc9 = [[0, 1, 2], [2, 4, 5], [1, 3, 4]]
  s9 = [[[1, 1, -1, -1], [1, -1, -1, 1], [1, 1, 1, 1]], [[1, 1, 1, 1], [1, -1, 1, -1], [1, 1, -1, -1]]]
  cd_g9 = lonarr(54, 4, 3)
  sg9 = dblarr(54, 4)
  for half = 0, 1 do for i = 0, 8 do for type = 0, 2 do begin
    e = type + 3 * i + 27 * half
    for j = 0, 3 do begin
      sg9[e, j] = s9[j, type, half]
      for kind = 0, 2 do cd_g9[e, j, kind] = kc9[type, kind] * 46 + 9 * j + i
    endfor
  endfor
  kc5 = [[0, 2], [2, 5], [1, 4]]
  s5 = [[-1, 1], [1, -1]]
  cd_g5 = lonarr(20, 2, 3)
  sg5 = dblarr(20)
  for half = 0, 1 do for i = 0, 4 do for type = 0, 1 do begin
    e = type + 2 * i + 10 * half
    sg5[e] = s5[type, half]
    for j = 0, 1 do for kind = 0, 2 do cd_g5[e, j, kind] = kc5[type, kind] * 46 + 36 + 5 * j + i
  endfor
  cd_s92 = rebin(reform(sg9[*, 1], 54, 1, 1), 54, 1, 3, /sample)
  cd_s93 = rebin(reform(sg9[*, 2], 54, 1, 1), 54, 1, 3, /sample)
  cd_s94 = rebin(reform(sg9[*, 3], 54, 1, 1), 54, 1, 3, /sample)
  cd_s52 = rebin(reform(sg5, 20, 1, 1), 20, 1, 3, /sample)
  ; Columns of the second halves (multiplied by sin(tilt)).
  cd_ih1 = [27 + lindgen(27), 64 + lindgen(10)]

  ; --- Region 2 plasma sheet (R2SHEET): coefficients a1..a80, b1..b80 and
  ; c1..c80 of BX, BY and BZ. Element (k, g) of cX_p is the coefficient of t_p
  ; (p = 0: constant, 1..3: T1..T3) in group g (constant, C1P, C2P, C3P for
  ; BX and BZ; S1P..S4P for BY) of latitude term k (S1..S5).
  ra = [ $
    8.0719d0, -7.39582d0, -7.62341d0, 0.684671d0, -13.5672d0, 11.6681d0, 13.1154d0, -0.890217d0, $
    7.78726d0, -5.38346d0, -8.08738d0, 0.609385d0, -2.7041d0, 3.53741d0, 3.15549d0, -1.11069d0, $
    -8.47555d0, 0.278122d0, 2.73514d0, 4.55625d0, 13.1134d0, 1.15848d0, -3.52648d0, -8.24698d0, $
    -6.8571d0, -2.81369d0, 2.03795d0, 4.64383d0, 2.49309d0, -1.22041d0, -1.67432d0, -0.422526d0, $
    -5.39796d0, 7.10326d0, 5.5373d0, -13.1918d0, 4.67853d0, -7.60329d0, -2.53066d0, 7.76338d0, $
    5.60165d0, 5.34816d0, -4.56441d0, 7.05976d0, -2.62723d0, -0.529078d0, 1.42019d0, -2.93919d0, $
    55.6338d0, -1.55181d0, 39.8311d0, -80.6561d0, -46.9655d0, 32.8925d0, -6.32296d0, 19.7841d0, $
    124.731d0, 10.4347d0, -30.7581d0, 102.68d0, -47.4037d0, -3.31278d0, 9.37141d0, -50.0268d0, $
    -533.319d0, 110.426d0, 1000.2d0, -1051.4d0, 1619.48d0, 589.855d0, -1462.73d0, 1087.1d0, $
    -1994.73d0, -1654.12d0, 1263.33d0, -260.21d0, 1424.84d0, 1255.71d0, -956.733d0, 219.946d0]
  rb = [ $
    -9.08427d0, 10.6777d0, 10.3288d0, -0.969987d0, 6.45257d0, -8.42508d0, -7.97464d0, 1.41996d0, $
    -1.9249d0, 3.93575d0, 2.83283d0, -1.48621d0, 0.244033d0, -0.757941d0, -0.386557d0, 0.344566d0, $
    9.56674d0, -2.5365d0, -3.32916d0, -5.86712d0, -6.19625d0, 1.83879d0, 2.52772d0, 4.34417d0, $
    1.87268d0, -2.13213d0, -1.69134d0, -0.176379d0, -0.261359d0, 0.566419d0, 0.3138d0, -0.134699d0, $
    -3.83086d0, -8.4154d0, 4.77005d0, -9.31479d0, 37.5715d0, 19.3992d0, -17.9582d0, 36.4604d0, $
    -14.9993d0, -3.1442d0, 6.17409d0, -15.5519d0, 2.28621d0, -0.00891549d0, -0.462912d0, 2.47314d0, $
    41.7555d0, 208.614d0, -45.7861d0, -77.8687d0, 239.357d0, -67.9226d0, 66.8743d0, 238.534d0, $
    -112.136d0, 16.2069d0, -40.4706d0, -134.328d0, 21.56d0, -0.201725d0, 2.21d0, 32.5855d0, $
    -108.217d0, -1005.98d0, 585.753d0, 323.668d0, -817.056d0, 235.75d0, -560.965d0, -576.892d0, $
    684.193d0, 85.0275d0, 168.394d0, 477.776d0, -289.253d0, -123.216d0, 75.6501d0, -178.605d0]
  rc = [ $
    1167.61d0, -917.782d0, -1253.2d0, -274.128d0, -1538.75d0, 1257.62d0, 1745.07d0, 113.479d0, $
    393.326d0, -426.858d0, -641.1d0, 190.833d0, -29.9435d0, -1.04881d0, 117.125d0, -25.7663d0, $
    -1168.16d0, 910.247d0, 1239.31d0, 289.515d0, 1540.56d0, -1248.29d0, -1727.61d0, -131.785d0, $
    -394.577d0, 426.163d0, 637.422d0, -187.965d0, 30.0348d0, 0.221898d0, -116.68d0, 26.0291d0, $
    12.6804d0, 4.84091d0, 1.18166d0, -2.75946d0, -17.9822d0, -6.80357d0, -1.47134d0, 3.02266d0, $
    4.79648d0, 0.665255d0, -0.256229d0, -0.0857282d0, -0.588997d0, 0.0634812d0, 0.164303d0, -0.15285d0, $
    22.2524d0, -22.4376d0, -3.85595d0, 6.07625d0, -105.959d0, -41.6698d0, 0.378615d0, 1.55958d0, $
    44.3981d0, 18.8521d0, 3.19466d0, 5.89142d0, -8.63227d0, -2.36418d0, -1.027d0, -2.31515d0, $
    1035.38d0, 2040.66d0, -131.881d0, -744.533d0, -3274.93d0, -4845.61d0, 482.438d0, 1567.43d0, $
    1354.02d0, 2040.47d0, -151.653d0, -845.012d0, -111.723d0, -265.343d0, -26.1171d0, 216.632d0]
  ; Array index p + 4*g + 16*k holds the coefficient number p + 4*g + 16*k + 1.
  ra = reform(ra, 4, 4, 5) & rb = reform(rb, 4, 4, 5) & rc = reform(rc, 4, 4, 5)
  sx0 = transpose(reform(ra[0, *, *], 4, 5)) & sx1 = transpose(reform(ra[1, *, *], 4, 5))
  sx2 = transpose(reform(ra[2, *, *], 4, 5)) & sx3 = transpose(reform(ra[3, *, *], 4, 5))
  sy0 = transpose(reform(rb[0, *, *], 4, 5)) & sy1 = transpose(reform(rb[1, *, *], 4, 5))
  sy2 = transpose(reform(rb[2, *, *], 4, 5)) & sy3 = transpose(reform(rb[3, *, *], 4, 5))
  sz0 = transpose(reform(rc[0, *, *], 4, 5)) & sz1 = transpose(reform(rc[1, *, *], 4, 5))
  sz2 = transpose(reform(rc[2, *, *], 4, 5)) & sz3 = transpose(reform(rc[3, *, *], 4, 5))
  ; Nonlinear parameters PNONX1..8, PNONY1..8, PNONZ1..8. The latitude
  ; exponents 1..5 are negative for the first 3 (X, Z) or 2 (Y) terms.
  pnx = [-19.0969d0, -9.28828d0, -0.129687d0, 5.58594d0, 22.5055d0, 0.048375d0, 0.0396953d0, 0.0579023d0]
  pny = [-13.675d0, -6.70625d0, 2.31875d0, 11.4062d0, 20.4562d0, 0.047875d0, 0.036375d0, 0.05675d0]
  pnz = [-16.7125d0, -16.4625d0, -0.1625d0, 5.1d0, 23.7125d0, 0.0355625d0, 0.031875d0, 0.053875d0]
  ; FEXP prefactor sqrt(-2 a e) for the negative exponents.
  gx = dblarr(3) & for i = 0, 2 do gx[i] = sqrt(-2d0 * pnx[i] * exp(1d0))
  gy = dblarr(2) & for i = 0, 1 do gy[i] = sqrt(-2d0 * pny[i] * exp(1d0))

  ; --- Region 2 outside the plasma sheet (R2OUTER): 11 circular loops,
  ; namely the three crossed pairs (CROSSLP), one loop (CIRCLE) and the
  ; four symmetric loops of LOOPS4.
  ro_pl = [-34.105d0, -2.00019d0, 628.639d0, 73.4847d0, 12.5162d0]
  ro_pn = [0.55d0, 0.694d0, 0.0031d0, 1.55d0, 2.8d0, 0.1375d0, -0.7d0, 0.2d0, 0.9625d0, $
    -2.994d0, 2.925d0, -1.775d0, 4.3d0, -0.275d0, 2.7d0, 0.4312d0, 1.55d0]
  ro_cal = cos(ro_pn[[2, 5, 8]])
  ro_sal = sin(ro_pn[[2, 5, 8]])
  ro_rl = [ro_pn[1], ro_pn[1], ro_pn[4], ro_pn[4], ro_pn[7], ro_pn[7], ro_pn[10], replicate(ro_pn[14], 4)]
  ; Region 2 inside (R2INNER).
  ri_pl = [154.185d0, -2.12446d0, 0.0601735d0, -0.00153954d0, 3.55077d-05, 29.9996d0, 262.886d0, 99.9132d0]
  ri_pn = [-8.1902d0, 6.5239d0, 5.504d0, 7.7815d0, 0.8573d0, 3.0986d0, 0.0774d0, -0.038d0]

  cc = { $
    t96a: t96a, $
    ; Cartesian shields
    sh_ncol: ncol, sh_nf0: nf0, $
    sh_ky: reform(ky, 1, ncol), sh_kx: reform(kx, 1, ncol), $
    sh_kz0: reform(kz[0:nf0 - 1], 1, nf0), sh_nkz0: reform(-kz[0:nf0 - 1], 1, nf0), $
    sh_kz1: reform(kz[nf0:*], 1, ncol - nf0), $
    sh_n0: g0[1] - g0[0] + 1, sh_n1: g1[1] - g1[0] + 1, sh_n2: g2[1] - g2[0] + 1, $
    sh_n3: g3[1] - g3[0] + 1, $
    sh_g0a0: reform(a0[g0[0]:g0[1]], 1, g0[1] - g0[0] + 1), $
    sh_g0a1: reform(a1[g0[0]:g0[1]], 1, g0[1] - g0[0] + 1), $
    sh_g1a0: reform(a0[g1[0]:g1[1]], 1, g1[1] - g1[0] + 1), $
    sh_g1a1: reform(a1[g1[0]:g1[1]], 1, g1[1] - g1[0] + 1), $
    sh_g2a0: reform(a0[g2[0]:g2[1]], 1, g2[1] - g2[0] + 1), $
    sh_g2a1: reform(a1[g2[0]:g2[1]], 1, g2[1] - g2[0] + 1), $
    sh_g3a0: reform(a0[g3[0]:g3[1]], 1, g3[1] - g3[0] + 1), $
    sh_g3a1: reform(a1[g3[0]:g3[1]], 1, g3[1] - g3[0] + 1), $
    ; Ring current and tail disk
    rc_f: rc_f, rc_beta: rc_beta, td_f: td_f, td_beta: td_beta, $
    rd_frow: reform([rc_f, td_f], 1, 6), rd_brow: reform([rc_beta, td_beta], 1, 6), $
    tr_c1: tr_c1, tr_rpsfac: tr_rpsfac, $
    t87_w: reform([1d0, -0.5d0, -0.5d0], 1, 3), $
    ; Interconnection field
    ic_rp: ic_rp, ic_rr: ic_rr, ic_sqpr: ic_sqpr, ic_a: ica[0:8], $
    ic_rprow: reform(ic_rp, 1, 9), ic_rrrow: reform(ic_rr, 1, 9), $
    ic_sqprrow: reform(ic_sqpr, 1, 9), ic_arow: reform(ica[0:8], 1, 9), $
    ; Dipole shielding: length scales and amplitudes of CYLHARM | CYLHAR1
    ds_div: reform([ds_a1[6:11], ds_a2[6:11]], 1, 12), $
    ds_w: reform([ds_a1[0:5], ds_a2[0:5]], 1, 12), $
    ; Region 1
    b1_c1: b1_c1, b1_c2: b1_c2, b1_q: b1_q, $
    b1_tnoonn: (90d0 - 78d0) * 0.01745329d0, $
    b1_tnoons: !dpi - (90d0 - 78d0) * 0.01745329d0, $
    b1_dtetdn: (78d0 - 70d0) * 0.01745329d0, $
    dl_sx: dl_sx, dl_yd: dl_yd, dl_r: dl_r, dl_c: dl_c, dl_zero: dl_zero, $
    dl_sxrow: reform(dl_sx, 1, 12), dl_ydrow: reform(dl_yd, 1, 12), $
    dl_rrow: reform(dl_r, 1, 12), dl_crow: reform(dl_c, 1, 12), $
    dl_zi: dl_zi, dl_nz: dl_nz, $
    o1_r: o1_r, o1_c: o1_c, o2_r: o2_r, o2_c: o2_c, $
    o_xc0: xcentre[0], o_xc1: xcentre[1], o_cal: cos(tilt), o_sal: sin(tilt), $
    o_rl3: reform([radius[0], radius[0], radius[1]], 1, 3), $
    cd_dx: cd_dx, cd_xd9: cd_xd9, cd_yd9: cd_yd9, cd_zd9: cd_zd9, cd_zd5: cd_zd5, $
    cd_xd9row: reform(cd_xd9, 1, 9), cd_yd9row: reform(cd_yd9, 1, 9), $
    cd_zd9row: reform(cd_zd9, 1, 9), cd_zd5row: reform(cd_zd5, 1, 5), $
    cd_mrow: reform(lindgen(5), 1, 5), cd_m1row: reform(dindgen(5) + 1d0, 1, 5), $
    cd_ix9: 5L + 3L * lindgen(9), cd_ix5: 59L + 2L * lindgen(5), $
    cd_g9: cd_g9, cd_g5: cd_g5, cd_s92: cd_s92, cd_s93: cd_s93, cd_s94: cd_s94, cd_s52: cd_s52, $
    cd_ih1: cd_ih1, cd_ones74: replicate(1d0, 74), $
    idx12: lindgen(12), idx5: lindgen(5), $
    ; Region 2
    r2_t1: -(0.03d0 + 0.015d0), r2_t2: -0.03d0 + 0.015d0, r2_t3: 0.03d0 - 0.015d0, $
    r2_t4: 0.03d0 + 0.015d0, $
    sx0: sx0, sx1: sx1, sx2: sx2, sx3: sx3, sy0: sy0, sy1: sy1, sy2: sy2, sy3: sy3, $
    sz0: sz0, sz1: sz1, sz2: sz2, sz3: sz3, $
    pnx: pnx, pny: pny, pnz: pnz, gx: gx, gy: gy, $
    p6x: pnx[5] ^ 2, p7x3: pnx[6] ^ 3, p7x: pnx[6] ^ 2, p8x: pnx[7] ^ 2, p8x4: pnx[7] ^ 4, $
    p6y: pny[5] ^ 2, p7y3: pny[6] ^ 3, p7y: pny[6] ^ 2, p8y: pny[7] ^ 2, p8y4: pny[7] ^ 4, $
    p6z: pnz[5] ^ 2, p7z3: pnz[6] ^ 3, p7z: pnz[6] ^ 2, p8z: pnz[7] ^ 2, p8z4: pnz[7] ^ 4, $
    ax_neg: pnx[0:2], ax_pos: pnx[3:4], ay_neg: pny[0:1], ay_pos: pny[2:4], $
    az_neg: pnz[0:2], az_pos: pnz[3:4], $
    ro_pl: ro_pl, ro_pn: ro_pn, ro_calrow: reform(ro_cal, 1, 3), ro_salrow: reform(ro_sal, 1, 3), $
    ro_rl: reform(ro_rl, 1, 11), $
    ro_ct: cos(ro_pn[15]), ro_st: sin(ro_pn[15]), ro_cp: cos(ro_pn[16]), ro_sp: sin(ro_pn[16]), $
    ri_pl: ri_pl, ri_pn: ri_pn, ri_rl: reform(replicate(ri_pn[3], 4), 1, 4), $
    ri_ct: cos(ri_pn[4]), ri_st: sin(ri_pn[4]), ri_cp: cos(ri_pn[5]), ri_sp: sin(ri_pn[5])}

  ; Copy the constants into the per-routine common blocks (a common
  ; variable is read without the copy that a structure field access makes).
  cd_g9 = cc.cd_g9 & cd_g5 = cc.cd_g5 & cd_s92 = cc.cd_s92 & cd_s93 = cc.cd_s93 & cd_s94 = cc.cd_s94 & cd_s52 = cc.cd_s52 & cd_ih1 = cc.cd_ih1 & cd_ones74 = cc.cd_ones74
  b1_c1 = cc.b1_c1 & b1_c2 = cc.b1_c2 & b1_dtetdn = cc.b1_dtetdn & b1_q = cc.b1_q
  b1_tnoonn = cc.b1_tnoonn & b1_tnoons = cc.b1_tnoons & cd_dx = cc.cd_dx & cd_ix5 = cc.cd_ix5
  cd_ix9 = cc.cd_ix9 & cd_m1row = cc.cd_m1row & cd_mrow = cc.cd_mrow & cd_xd9 = cc.cd_xd9
  cd_xd9row = cc.cd_xd9row & cd_yd9 = cc.cd_yd9 & cd_yd9row = cc.cd_yd9row & cd_zd5 = cc.cd_zd5
  cd_zd5row = cc.cd_zd5row & cd_zd9 = cc.cd_zd9 & cd_zd9row = cc.cd_zd9row & dl_c = cc.dl_c
  dl_crow = cc.dl_crow & dl_nz = cc.dl_nz & dl_r = cc.dl_r & dl_rrow = cc.dl_rrow
  dl_sx = cc.dl_sx & dl_sxrow = cc.dl_sxrow & dl_yd = cc.dl_yd & dl_ydrow = cc.dl_ydrow
  dl_zero = cc.dl_zero & dl_zi = cc.dl_zi & idx12 = cc.idx12 & idx5 = cc.idx5
  o1_c = cc.o1_c & o1_r = cc.o1_r & o2_c = cc.o2_c & o2_r = cc.o2_r
  o_cal = cc.o_cal & o_rl3 = cc.o_rl3 & o_sal = cc.o_sal & o_xc0 = cc.o_xc0
  o_xc1 = cc.o_xc1
  ax_neg = cc.ax_neg & ax_pos = cc.ax_pos & ay_neg = cc.ay_neg & ay_pos = cc.ay_pos
  az_neg = cc.az_neg & az_pos = cc.az_pos & gx = cc.gx & gy = cc.gy
  p6x = cc.p6x & p6y = cc.p6y & p6z = cc.p6z & p7x = cc.p7x
  p7x3 = cc.p7x3 & p7y = cc.p7y & p7y3 = cc.p7y3 & p7z = cc.p7z
  p7z3 = cc.p7z3 & p8x = cc.p8x & p8x4 = cc.p8x4 & p8y = cc.p8y
  p8y4 = cc.p8y4 & p8z = cc.p8z & p8z4 = cc.p8z4 & pnx = cc.pnx
  pny = cc.pny & pnz = cc.pnz & r2_t1 = cc.r2_t1 & r2_t2 = cc.r2_t2
  r2_t3 = cc.r2_t3 & r2_t4 = cc.r2_t4 & ri_cp = cc.ri_cp & ri_ct = cc.ri_ct
  ri_pl = cc.ri_pl & ri_pn = cc.ri_pn & ri_rl = cc.ri_rl & ri_sp = cc.ri_sp
  ri_st = cc.ri_st & ro_calrow = cc.ro_calrow & ro_cp = cc.ro_cp & ro_ct = cc.ro_ct
  ro_pl = cc.ro_pl & ro_pn = cc.ro_pn & ro_rl = cc.ro_rl & ro_salrow = cc.ro_salrow
  ro_sp = cc.ro_sp & ro_st = cc.ro_st & sx0 = cc.sx0 & sx1 = cc.sx1
  sx2 = cc.sx2 & sx3 = cc.sx3 & sy0 = cc.sy0 & sy1 = cc.sy1
  sy2 = cc.sy2 & sy3 = cc.sy3 & sz0 = cc.sz0 & sz1 = cc.sz1
  sz2 = cc.sz2 & sz3 = cc.sz3
  ds_div = cc.ds_div & ds_w = cc.ds_w
  ic_a = cc.ic_a & ic_arow = cc.ic_arow & ic_rp = cc.ic_rp & ic_rprow = cc.ic_rprow
  ic_rr = cc.ic_rr & ic_rrrow = cc.ic_rrrow & ic_sqpr = cc.ic_sqpr & ic_sqprrow = cc.ic_sqprrow
  t96a = cc.t96a
  sh_g0a0 = cc.sh_g0a0 & sh_g0a1 = cc.sh_g0a1 & sh_g1a0 = cc.sh_g1a0 & sh_g1a1 = cc.sh_g1a1
  sh_g2a0 = cc.sh_g2a0 & sh_g2a1 = cc.sh_g2a1 & sh_g3a0 = cc.sh_g3a0 & sh_g3a1 = cc.sh_g3a1
  sh_kx = cc.sh_kx & sh_ky = cc.sh_ky & sh_kz0 = cc.sh_kz0 & sh_kz1 = cc.sh_kz1
  sh_n0 = cc.sh_n0 & sh_n1 = cc.sh_n1 & sh_n2 = cc.sh_n2 & sh_n3 = cc.sh_n3
  sh_ncol = cc.sh_ncol & sh_nf0 = cc.sh_nf0 & sh_nkz0 = cc.sh_nkz0
  rc_beta = cc.rc_beta & rc_f = cc.rc_f & rd_brow = cc.rd_brow & rd_frow = cc.rd_frow
  t87_w = cc.t87_w & td_beta = cc.td_beta & td_f = cc.td_f & tr_c1 = cc.tr_c1
  tr_rpsfac = cc.tr_rpsfac
end

;+
; Function:
;     spd_geopack_t96_rep
;
; Purpose:
;     Expand a per-point n-vector to [n,k] by exact replication (REBIN with
;     /SAMPLE). A scalar (a quantity shared by all points) is returned as is.
;-

function spd_geopack_t96_rep, v, k
  compile_opt idl2, hidden

  if n_elements(v) le 1 then return, v
  return, rebin(v, n_elements(v), k, /sample)
end

;+
; Function:
;     spd_geopack_t96_pick
;
; Purpose:
;     Subset of a per-point quantity for the points IDX. Shared scalars are
;     returned unchanged, and a subset of one point is returned as a scalar
;     (the routines evaluate one point with scalars).
;-

function spd_geopack_t96_pick, v, idx
  compile_opt idl2, hidden

  if n_elements(v) le 1 then return, v
  if n_elements(idx) eq 1 then return, v[idx[0]]
  return, v[idx]
end

;+
; Function:
;     spd_geopack_t96_matvec
;
; Purpose:
;     Combine basis fields with amplitudes: D is [3, m, k] (component, point,
;     basis field), COEF has k elements. Returns the [3*m] vector of
;     D[*, p, *] # COEF for every point p.
;
;     The original evaluates one [3,k] # COEF product per point. IDL's matrix
;     product is not a sequential sum (on arm64 it gives other bits than an
;     explicit loop), and its kernel depends on the matrix size: with [3n,k]
;     matrices, the rows reproduce the one-point products up to n = 13 for
;     k = 26 and n = 5 for k = 79 (tested in IDL 9.2 and 9.3), but not
;     beyond. The rows are therefore processed in blocks of 12 (4 points).
;-

function spd_geopack_t96_matvec, d, coef
  compile_opt idl2, hidden

  k = n_elements(coef)
  nr = n_elements(d) / k
  if nr eq 3 then return, reform(d, 3, k) # coef
  dd = reform(d, nr, k)
  f = dblarr(nr)
  for r0 = 0L, nr - 1, 12 do begin
    r1 = (r0 + 11) < (nr - 1)
    f[r0:r1] = dd[r0:r1, *] # coef
  endfor
  return, f
end

;+
; Function:
;     spd_geopack_t96_xksi
;
; Purpose:
;     Locate a point relative to the region 2 current sheet: XKSI is the
;     difference between the dipole-like field line parameter
;     alpha = (f^2 + g^2) / (f^2 + g^2 + h^2)^1.5 of the stretched point
;     (f, g, h) and the value sin^2(theta) at the sheet boundary.
;     Element-wise; the two branches are applied with WHERE masks.
;-

function spd_geopack_t96_xksi, x, y, z
  compile_opt idl2

  a11a12 = 0.305662d0
  a21a22 = -0.383593d0
  a41a42 = 0.2677733d0
  a51a52 = -0.097656d0
  a61a62 = -0.636034d0
  b11b12 = -0.359862d0
  b21b22 = 0.424706d0
  c61c62 = -0.126366d0
  c71c72 = 0.292578d0
  r0 = 1.21563d0
  dr = 7.50937d0
  tnoon = 0.3665191d0
  dteta = 0.09599309d0
  dr2 = dr * dr
  x2 = x * x
  y2 = y * y
  z2 = z * z
  r2 = x2 + y2 + z2
  r = sqrt(r2)
  xr = x / r
  yr = y / r
  zr = z / r
  ; Stretching amplitude: 0 inside R0.
  pr = sqrt((r - r0) ^ 2 + dr2) - dr
  w = where(r lt r0, nw)
  if nw gt 0 then pr[w] = 0d0
  f = x + pr * (a11a12 + a21a22 * xr + a41a42 * xr * xr + a51a52 * yr * yr + a61a62 * zr * zr)
  g = y + pr * (b11b12 * yr + b21b22 * xr * yr)
  h = z + pr * (c61c62 * zr + c71c72 * xr * zr)
  g2 = g * g
  fgh = f ^ 2 + g2 + h ^ 2
  fgh32 = sqrt(fgh) ^ 3
  fchsg2 = f ^ 2 + g2
  sqfchsg2 = sqrt(fchsg2)
  alpha = fchsg2 / fgh32
  theta = tnoon + 0.5d0 * dteta * (1d0 - f / sqfchsg2)
  phi = sin(theta) ^ 2
  xksi = alpha - phi
  ; Close to the axis of the stretched frame XKSI is -1.
  w = where(fchsg2 lt 1d-05, nw)
  if nw gt 0 then xksi[w] = -1d0
  return, xksi
end

;+
; Procedure:
;     spd_geopack_t96_shields
;
; Purpose:
;     Evaluate the five Cartesian shielding fields of T96 together:
;     column 0 ARC (ring current), 1 ATAIL2 and 2 ATAIL3 (tail modes),
;     3 BIRK1SHLD (region 1), 4 BIRK2SHL (region 2). Each is the sum of two
;     symmetry families of harmonics exp(x*kx) * cos/sin(y*ky) * sin/cos(z*kz),
;     every one satisfying Laplace's equation, with weights
;       family 0: a[j] + a[j+1] * cos(tilt)
;       family 1: sin(tilt) * (a[j] + a[j+1] * (4 cos(tilt)^2 - 1))
;     (sin(3*tilt)/sin(tilt) written so that it stays regular at zero tilt).
;
; Inputs:
;     X, Y, Z (RE), SPS = sin(tilt), CPSA = sqrt(1 - SPS^2) (tilt cosine used
;     by TAILRC96 for tables 0-2) and CPSB = cos(tilt) (used for tables 3-4).
;
; Outputs:
;     SX, SY, SZ: [5] (one point) or [n,5] field components.
;
; Optimization: all harmonics of the five tables are evaluated with one set
; of array operations (padded layout, see spd_geopack_t96_init); each
; table/family sum is the original TOTAL over its harmonics (one TOTAL over
; a dimension for all ten), and the two families are added as in the
; original (0 + family 0, then + family 1).
;-

pro spd_geopack_t96_shields, x, y, z, sps, cpsa, cpsb, sx, sy, sz
  compile_opt idl2
  common spd_geopack_t96_c_shield, sh_g0a0, sh_g0a1, sh_g1a0, sh_g1a1, sh_g2a0, sh_g2a1, sh_g3a0, $
    sh_g3a1, sh_kx, sh_ky, sh_kz0, sh_kz1, sh_n0, sh_n1, sh_n2, sh_n3, sh_ncol, sh_nf0, sh_nkz0

  n = n_elements(x)
  nc = sh_ncol
  nf0 = sh_nf0
  n0 = sh_n0 & n1 = sh_n1 & n2 = sh_n2 & n3 = sh_n3
  qa = 4d0 * cpsa ^ 2 - 1d0
  qb = 4d0 * cpsb ^ 2 - 1d0
  if n eq 1 then begin
    sdim = 0
    ky = sh_ky & kx = sh_kx
    kz0 = sh_kz0 & nkz0 = sh_nkz0 & kz1 = sh_kz1
    g0a0 = sh_g0a0 & g0a1 = sh_g0a1 & g1a0 = sh_g1a0 & g1a1 = sh_g1a1
    g2a0 = sh_g2a0 & g2a1 = sh_g2a1 & g3a0 = sh_g3a0 & g3a1 = sh_g3a1
    xe = x & ye = y & ze0 = z & ze1 = z
    ca0 = cpsa & cb1 = cpsb & sa2 = sps & qa2 = qa & sb3 = sps & qb3 = qb
  endif else begin
    sdim = 2
    ky = rebin(sh_ky, n, nc, /sample) & kx = rebin(sh_kx, n, nc, /sample)
    kz0 = rebin(sh_kz0, n, nf0, /sample) & nkz0 = rebin(sh_nkz0, n, nf0, /sample)
    kz1 = rebin(sh_kz1, n, nc - nf0, /sample)
    g0a0 = rebin(sh_g0a0, n, n0, /sample) & g0a1 = rebin(sh_g0a1, n, n0, /sample)
    g1a0 = rebin(sh_g1a0, n, n1, /sample) & g1a1 = rebin(sh_g1a1, n, n1, /sample)
    g2a0 = rebin(sh_g2a0, n, n2, /sample) & g2a1 = rebin(sh_g2a1, n, n2, /sample)
    g3a0 = rebin(sh_g3a0, n, n3, /sample) & g3a1 = rebin(sh_g3a1, n, n3, /sample)
    xe = rebin(x, n, nc, /sample) & ye = rebin(y, n, nc, /sample)
    ze0 = rebin(z, n, nf0, /sample) & ze1 = rebin(z, n, nc - nf0, /sample)
    ca0 = spd_geopack_t96_rep(cpsa, n0) & cb1 = spd_geopack_t96_rep(cpsb, n1)
    sa2 = spd_geopack_t96_rep(sps, n2) & qa2 = spd_geopack_t96_rep(qa, n2)
    sb3 = spd_geopack_t96_rep(sps, n3) & qb3 = spd_geopack_t96_rep(qb, n3)
  endelse
  yk = ye * ky
  cy = cos(yk)
  sy_ = sin(yk)
  zk0 = ze0 * kz0
  zk1 = ze1 * kz1
  ; Family 0: phase sin(z kz), d/dz -kz cos(z kz); family 1: cos(z kz), kz sin(z kz).
  phase = [[sin(zk0)], [cos(zk1)]]
  dz = [[nkz0 * cos(zk0)], [kz1 * sin(zk1)]]
  weight = [[g0a0 + g0a1 * ca0], [g1a0 + g1a1 * cb1], [sa2 * (g2a0 + g2a1 * qa2)], $
    [sb3 * (g3a0 + g3a1 * qb3)]]
  weight = weight * exp(xe * kx)
  tx = weight * kx * cy * phase
  ty = weight * ky * sy_ * phase
  tz = weight * cy * dz
  ; Segment sums (segment = table + 5*family), then 0 + family 0 + family 1.
  if n eq 1 then begin
    tx = total(reform(tx, 16, 10, /overwrite), 1, /double)
    ty = total(reform(ty, 16, 10, /overwrite), 1, /double)
    tz = total(reform(tz, 16, 10, /overwrite), 1, /double)
    sx = 0d0 + (-tx[0:4]) + (-tx[5:9])
    sy = 0d0 + ty[0:4] + ty[5:9]
    sz = 0d0 + tz[0:4] + tz[5:9]
  endif else begin
    tx = total(reform(tx, n, 16, 10, /overwrite), 2, /double)
    ty = total(reform(ty, n, 16, 10, /overwrite), 2, /double)
    tz = total(reform(tz, n, 16, 10, /overwrite), 2, /double)
    sx = 0d0 + (-tx[*, 0:4]) + (-tx[*, 5:9])
    sy = 0d0 + ty[*, 0:4] + ty[*, 5:9]
    sz = 0d0 + tz[*, 0:4] + tz[*, 5:9]
  endelse
end

;+
; Procedure:
;     spd_geopack_t96_sheetterms
;
; Purpose:
;     Field terms of one or more finite-thickness current disks of scale BI
;     and amplitude FI: the loop body of RINGCURR96 and TAILDISK of T96_01
;     (the function AS of S1, S2 and its derivatives). Element-wise.
;
; Inputs:
;     BI, FI: scalars (one source) or [1,k] rows (all sources, one point).
;     XSV: XS for the ring current, XS - 4.5 for the tail disk.
;     The other inputs are the sheet geometry (see spd_geopack_t96_tailrc96).
;
; Outputs:
;     TX, TY, TZ: the terms added to BX, subtracted from BY, added to BZ.
;-

pro spd_geopack_t96_sheetterms, bi, fi, xsv, x, y, z, y2, dzetas, rhos, ddzetadx, ddzetady, $
  ddzetadz, drhosdx, drhosdy, drhosdz, xs, zsww, spss, cpss, dpsrr, tx, ty, tz
  compile_opt idl2

  s1 = sqrt((dzetas + bi) ^ 2 + (rhos + bi) ^ 2)
  s2 = sqrt((dzetas + bi) ^ 2 + (rhos - bi) ^ 2)
  ds1ddz = (dzetas + bi) / s1
  ds2ddz = (dzetas + bi) / s2
  ds1drhos = (rhos + bi) / s1
  ds2drhos = (rhos - bi) / s2
  ds1dx = ds1ddz * ddzetadx + ds1drhos * drhosdx
  ds1dy = ds1ddz * ddzetady + ds1drhos * drhosdy
  ds1dz = ds1ddz * ddzetadz + ds1drhos * drhosdz
  ds2dx = ds2ddz * ddzetadx + ds2drhos * drhosdx
  ds2dy = ds2ddz * ddzetady + ds2drhos * drhosdy
  ds2dz = ds2ddz * ddzetadz + ds2drhos * drhosdz
  s1ts2 = s1 * s2
  s1ps2 = s1 + s2
  s1ps2sq = s1ps2 ^ 2
  fac1 = sqrt(s1ps2sq - (2d0 * bi) ^ 2)
  as0 = fac1 / (s1ts2 * s1ps2sq)
  term1 = 1d0 / (s1ts2 * s1ps2 * fac1)
  fac2 = as0 / s1ps2sq
  dasds1 = term1 - fac2 / s1 * (s2 * s2 + s1 * (3d0 * s1 + 4d0 * s2))
  dasds2 = term1 - fac2 / s2 * (s1 * s1 + s2 * (3d0 * s2 + 4d0 * s1))
  dasdx = dasds1 * ds1dx + dasds2 * ds2dx
  dasdy = dasds1 * ds1dy + dasds2 * ds2dy
  dasdz = dasds1 * ds1dz + dasds2 * ds2dz
  tx = fi * ((2d0 * as0 + y * dasdy) * spss - xsv * dasdz + as0 * dpsrr * (y2 * cpss + z * zsww))
  ty = fi * y * (as0 * dpsrr * xs + dasdz * cpss + dasdx * spss)
  tz = fi * ((2d0 * as0 + y * dasdy) * cpss + xsv * dasdx - as0 * dpsrr * (x * zsww + y2 * spss))
end

;+
; Procedure:
;     spd_geopack_t96_sheetsum
;
; Purpose:
;     Sum the disk terms over the source scales BETA with amplitudes F for
;     several points (loop over the scales with vector arithmetic):
;     bx = 0 + t0 + t1 ..., by = 0 - t0 - t1 ..., bz like bx.
;-

pro spd_geopack_t96_sheetsum, beta, f, xsv, x, y, z, y2, dzetas, rhos, ddzetadx, ddzetady, $
  ddzetadz, drhosdx, drhosdy, drhosdz, xs, zsww, spss, cpss, dpsrr, bx, by, bz
  compile_opt idl2

  bx = 0d0
  by = 0d0
  bz = 0d0
  for i = 0, n_elements(beta) - 1 do begin
    spd_geopack_t96_sheetterms, beta[i], f[i], xsv, x, y, z, y2, dzetas, rhos, ddzetadx, ddzetady, $
      ddzetadz, drhosdx, drhosdy, drhosdz, xs, zsww, spss, cpss, dpsrr, tx, ty, tz
    bx = bx + tx
    by = by - ty
    bz = bz + tz
  endfor
end

;+
; Procedure:
;     spd_geopack_t96_tailrc96
;
; Purpose:
;     Evaluate, for unit amplitudes, the ring current and the two T96 tail
;     modes (TAILRC96 without its shielding fields, which are evaluated by
;     spd_geopack_t96_shields):
;       * the geometry of the warped, tilt-hinged current sheet (sheet
;         coordinates XS, ZS, their derivatives, the half-thickness D and the
;         distance DZETAS from the sheet),
;       * the ring current (RINGCURR96: a disk current of half-thickness
;         D = 2 RE without transverse warp),
;       * tail mode 2, the finite-thickness tail current disk (TAILDISK,
;         centred XSHIFT = 4.5 RE tailward),
;       * tail mode 3, the asymptotic field of the distant cross-tail current
;         sheet and two return sheets at z = +-40 RE (TAIL87).
;
; Inputs:
;     SPS: sine of the tilt; X, Y, Z: positions (scalars or n-vectors).
;
; Outputs:
;     BXRC, BYRC, BZRC: ring current; BXT2, BYT2, BZT2: tail disk;
;     BXT3, BZT3: tail sheets (no Y component).
;
; Optimization: for one point the two ring-current scales and the four
; tail-disk scales are evaluated in one call of spd_geopack_t96_sheetterms
; on [1,6] rows (columns 0-1 ring current, 2-5 tail disk) and summed per
; system with TOTAL (as the original loops, from 0); the three tail sheets
; are the columns of [1,3] / [n,3] arrays.
;-

pro spd_geopack_t96_tailrc96, sps, x, y, z, bxrc, byrc, bzrc, bxt2, byt2, bzt2, bxt3, bzt3
  compile_opt idl2
  common spd_geopack_t96_c_tail, rc_beta, rc_f, rd_brow, rd_frow, t87_w, td_beta, td_f, tr_c1, $
    tr_rpsfac

  n = n_elements(x)

  ; --- Sheet geometry (warped, tilt-hinged current sheet).
  rh = 9d0
  dr2 = 16d0
  g = 10d0
  d0 = 2d0
  deltady = 10d0
  c1 = tr_c1
  spsc1 = sps / c1
  ; The hinging distance sets the asymptotic tail sheet displacement.
  rps = tr_rpsfac * sps
  r = sqrt(x * x + y * y + z * z)
  sq1 = sqrt((r + rh) ^ 2 + dr2)
  sq2 = sqrt((r - rh) ^ 2 + dr2)
  c = sq1 - sq2
  cs = (r + rh) / sq1 - (r - rh) / sq2
  spss = spsc1 / r * c
  cpss = sqrt(1d0 - spss ^ 2)
  dpsrr = sps / (r * r) * (cs * r - c) / sqrt((r * c1) ^ 2 - (c * sps) ^ 2)
  y2 = y * y
  wfac = y / (y2 * y2 + 10000d0)
  w = wfac * (y * y2)
  ws = 40000d0 * y * (wfac * wfac)
  warp = g * sps * w
  xs = x * cpss - z * spss
  zsww = z * cpss + x * spss
  zs = zsww + warp
  dxsx = cpss - x * zsww * dpsrr
  dxsy = -y * zsww * dpsrr
  dxsz = -spss - z * zsww * dpsrr
  dzsx = spss + x * xs * dpsrr
  dzsy = xs * y * dpsrr + g * sps * ws
  dzsz = cpss + xs * z * dpsrr
  d = d0 + deltady * (y2 / 400d0)
  dddy = deltady * y * 0.005d0
  dzetas = sqrt(zs ^ 2 + d ^ 2)
  ddzetadx = zs * dzsx / dzetas
  ddzetady = (zs * dzsy + d * dddy) / dzetas
  ddzetadz = zs * dzsz / dzetas

  ; --- Ring current geometry (half-thickness DR_ instead of D). The original
  ; also has DELTADX = 0, XD = 0 and XLDX = 4 for an X-dependent thickness:
  ; for finite X, D = D0 + 0 * FDX is exactly 2 and DDDX is exactly 0, so
  ; those two values are used directly.
  dr_ = 2d0
  dddx = 0d0
  rdzsy = xs * y * dpsrr
  ; The ring current bends in X and has no transverse warp.
  zr = zsww
  rdzetas = sqrt(zr ^ 2 + dr_ ^ 2)
  rrhos = sqrt(xs * xs + y2)
  rddzetadx = (zr * dzsx + dr_ * dddx) / rdzetas
  rddzetady = zr * rdzsy / rdzetas
  rddzetadz = zr * dzsz / rdzetas
  rdrhosdx = xs * dxsx / rrhos
  rdrhosdy = (xs * dxsy + y) / rrhos
  rdrhosdz = xs * dxsz / rrhos
  ; On the disk axis the radial derivatives are 0 and sign(y).
  w = where(rrhos lt 1d-05, nw)
  if nw gt 0 then begin
    rdrhosdx[w] = 0d0
    yw = y[w]
    rdrhosdy[w] = long(yw gt 0d0) - long(yw lt 0d0)
    rdrhosdz[w] = 0d0
  endif
  ; --- Tail disk geometry.
  xshift = 4.5d0
  shifted_x = xs - xshift
  trhos = sqrt(shifted_x * shifted_x + y2)
  tdrhosdx = shifted_x * dxsx / trhos
  tdrhosdy = (shifted_x * dxsy + y) / trhos
  tdrhosdz = shifted_x * dxsz / trhos
  w = where(trhos lt 1d-05, nw)
  if nw gt 0 then begin
    tdrhosdx[w] = 0d0
    yw = y[w]
    tdrhosdy[w] = long(yw gt 0d0) - long(yw lt 0d0)
    tdrhosdz[w] = 0d0
  endif
  if n_elements(x) eq 1 then begin
    spd_geopack_t96_sheetterms, rd_brow, rd_frow, [[xs], [xs], [shifted_x], [shifted_x], $
      [shifted_x], [shifted_x]], x, y, z, y2, $
      [[rdzetas], [rdzetas], [dzetas], [dzetas], [dzetas], [dzetas]], $
      [[rrhos], [rrhos], [trhos], [trhos], [trhos], [trhos]], $
      [[rddzetadx], [rddzetadx], [ddzetadx], [ddzetadx], [ddzetadx], [ddzetadx]], $
      [[rddzetady], [rddzetady], [ddzetady], [ddzetady], [ddzetady], [ddzetady]], $
      [[rddzetadz], [rddzetadz], [ddzetadz], [ddzetadz], [ddzetadz], [ddzetadz]], $
      [[rdrhosdx], [rdrhosdx], [tdrhosdx], [tdrhosdx], [tdrhosdx], [tdrhosdx]], $
      [[rdrhosdy], [rdrhosdy], [tdrhosdy], [tdrhosdy], [tdrhosdy], [tdrhosdy]], $
      [[rdrhosdz], [rdrhosdz], [tdrhosdz], [tdrhosdz], [tdrhosdz], [tdrhosdz]], $
      xs, zr, spss, cpss, dpsrr, sx, sy, sz
    bxrc = total(sx[0:1], /double)
    ; 0 - (t0 + t1 + ...) equals ((0 - t0) - t1) - ... bit for bit.
    byrc = 0d0 - total(sy[0:1], /double)
    bzrc = total(sz[0:1], /double)
    bxt2 = total(sx[2:5], /double)
    byt2 = 0d0 - total(sy[2:5], /double)
    bzt2 = total(sz[2:5], /double)
  endif else begin
    spd_geopack_t96_sheetsum, rc_beta, rc_f, xs, x, y, z, y2, rdzetas, rrhos, rddzetadx, $
      rddzetady, rddzetadz, rdrhosdx, rdrhosdy, rdrhosdz, xs, zr, spss, cpss, dpsrr, bxrc, byrc, bzrc
    spd_geopack_t96_sheetsum, td_beta, td_f, shifted_x, x, y, z, y2, dzetas, trhos, $
      ddzetadx, ddzetady, ddzetadz, tdrhosdx, tdrhosdy, tdrhosdz, xs, zsww, spss, $
      cpss, dpsrr, bxt2, byt2, bzt2
  endelse

  ; --- Tail sheets (TAIL87): central tail sheet and the two return sheets, in that order.
  height = [[z - rps + warp], [z - 40d0], [z + 40d0]]
  if n eq 1 then begin
    sdim = 0
    weight = t87_w
    xe = x
  endif else begin
    sdim = 2
    weight = rebin(t87_w, n, 3, /sample)
    xe = rebin(x, n, 3, /sample)
  endelse
  thickness2 = height ^ 2 + 9d0
  thickness = sqrt(thickness2)
  edge = -10d0 - xe
  u = xe + 1.261d0
  v = xe + 0.663d0

  ; Tabulated constants XN21 = 76.37, XNR = -0.1071 and ADLN = 0.13238005
  ; of TAIL87 in T96_01.
  l1 = alog(76.37d0 / (edge ^ 2 + thickness2))
  l2 = l1 + 0.13238005d0
  a1 = u ^ 2 + thickness2
  a2 = 1d0 / (v ^ 2 + thickness2)
  delta = thickness2 - v ^ 2
  s0 = (atan(edge / thickness) + 1.5707963d0) / thickness
  s1 = (0.5d0 * l1 + u * s0) / a1
  s2 = (v * a2 * l2 + 0.1071d0 - delta * a2 * s0) * a2
  g1 = (thickness2 * s0 - 0.5d0 * u * l1) / a1
  g2 = ((0.5d0 * delta * l2 + 2d0 * s0 * thickness2 * v) * a2 - 0.1071d0 * v) * a2

  bxt3 = total(weight * height * (0.391734d0 * s0 + 5.89715d0 * s1 + 24.6833d0 * s2), sdim, /double)
  bzt3 = total(weight * (-0.195867d0 * l1 + 5.89715d0 * g1 + 24.6833d0 * g2), sdim, /double)
end

;+
; Procedure:
;     spd_geopack_t96_r2sheet
;
; Purpose:
;     Evaluate the fitted region 2 field in the plasma sheet. Each component
;     is a sum over five latitude factors S1..S5 (FEXP for BX and BY, FEXP1
;     for BZ, of cos(colatitude)) of polynomials in the azimuthal harmonics
;     and in T1..T3, functions of the distance XKS from the current layer.
;
; Inputs:
;     X, Y, Z: solar-magnetic position. XKS: spd_geopack_t96_xksi(X, Y, Z),
;     computed once by the caller.
;
; Optimization: one point evaluates the five latitude terms as 5-element
; arrays (coefficients from the cache) and adds them explicitly in order;
; several points loop over the five terms with vector arithmetic. Both keep
; the original order of every sum and product.
;-

pro spd_geopack_t96_r2sheet, x, y, z, xks, bx, by, bz
  compile_opt idl2
  common spd_geopack_t96_c_birk2, ax_neg, ax_pos, ay_neg, ay_pos, az_neg, az_pos, gx, gy, p6x, p6y, $
    p6z, p7x, p7x3, p7y, p7y3, p7z, p7z3, p8x, p8x4, p8y, p8y4, p8z, p8z4, pnx, pny, pnz, r2_t1, $
    r2_t2, r2_t3, r2_t4, ri_cp, ri_ct, ri_pl, ri_pn, ri_rl, ri_sp, ri_st, ro_calrow, ro_cp, ro_ct, $
    ro_pl, ro_pn, ro_rl, ro_salrow, ro_sp, ro_st, sx0, sx1, sx2, sx3, sy0, sy1, sy2, sy3, sz0, sz1, $
    sz2, sz3

  t1x = xks / sqrt(xks ^ 2 + p6x)
  t2x = p7x3 / sqrt(xks ^ 2 + p7x) ^ 3
  t3x = xks / sqrt(xks ^ 2 + p8x) ^ 5 * 3.493856d0 * p8x4
  t1y = xks / sqrt(xks ^ 2 + p6y)
  t2y = p7y3 / sqrt(xks ^ 2 + p7y) ^ 3
  t3y = xks / sqrt(xks ^ 2 + p8y) ^ 5 * 3.493856d0 * p8y4
  t1z = xks / sqrt(xks ^ 2 + p6z)
  t2z = p7z3 / sqrt(xks ^ 2 + p7z) ^ 3
  t3z = xks / sqrt(xks ^ 2 + p8z) ^ 5 * 3.493856d0 * p8z4
  rho2 = x * x + y * y
  r = sqrt(rho2 + z * z)
  rho = sqrt(rho2)
  c1p = x / rho
  s1p = y / rho
  s2p = 2d0 * s1p * c1p
  c2p = c1p * c1p - s1p * s1p
  s3p = s2p * c1p + c2p * s1p
  c3p = c2p * c1p - s2p * s1p
  s4p = s3p * c1p + c3p * s1p
  ct = z / r
  if n_elements(x) eq 1 then begin
    ; Latitude factors: FEXP(ct, a) = sqrt(-2 a e) ct exp(a ct^2) for a < 0,
    ; ct exp(a (ct^2 - 1)) otherwise; FEXP1 without the ct prefactor.
    sx = [gx * ct * exp(ax_neg * ct * ct), ct * exp(ax_pos * (ct * ct - 1d0))]
    sy = [gy * ct * exp(ay_neg * ct * ct), ct * exp(ay_pos * (ct * ct - 1d0))]
    sz = [exp(az_neg * ct * ct), exp(az_pos * (ct * ct - 1d0))]
    q = sx0 + sx1 * t1x + sx2 * t2x + sx3 * t3x
    p = sx * (q[*, 0] + c1p * q[*, 1] + c2p * q[*, 2] + c3p * q[*, 3])
    bx = p[0] + p[1] + p[2] + p[3] + p[4]
    q = sy0 + sy1 * t1y + sy2 * t2y + sy3 * t3y
    p = sy * (s1p * q[*, 0] + s2p * q[*, 1] + s3p * q[*, 2] + s4p * q[*, 3])
    by = p[0] + p[1] + p[2] + p[3] + p[4]
    q = sz0 + sz1 * t1z + sz2 * t2z + sz3 * t3z
    p = sz * (q[*, 0] + c1p * q[*, 1] + c2p * q[*, 2] + c3p * q[*, 3])
    bz = p[0] + p[1] + p[2] + p[3] + p[4]
  endif else begin
    for k = 0, 4 do begin
      ax = pnx[k] & ay = pny[k] & az = pnz[k]
      if ax lt 0d0 then s = gx[k] * ct * exp(ax * ct * ct) else s = ct * exp(ax * (ct * ct - 1d0))
      term = s * (sx0[k, 0] + sx1[k, 0] * t1x + sx2[k, 0] * t2x + sx3[k, 0] * t3x + c1p $
        * (sx0[k, 1] + sx1[k, 1] * t1x + sx2[k, 1] * t2x + sx3[k, 1] * t3x) + c2p $
        * (sx0[k, 2] + sx1[k, 2] * t1x + sx2[k, 2] * t2x + sx3[k, 2] * t3x) + c3p $
        * (sx0[k, 3] + sx1[k, 3] * t1x + sx2[k, 3] * t2x + sx3[k, 3] * t3x))
      bx = (k eq 0) ? term : bx + term
      if ay lt 0d0 then s = gy[k] * ct * exp(ay * ct * ct) else s = ct * exp(ay * (ct * ct - 1d0))
      term = s * (s1p * (sy0[k, 0] + sy1[k, 0] * t1y + sy2[k, 0] * t2y + sy3[k, 0] * t3y) $
        + s2p * (sy0[k, 1] + sy1[k, 1] * t1y + sy2[k, 1] * t2y + sy3[k, 1] * t3y) $
        + s3p * (sy0[k, 2] + sy1[k, 2] * t1y + sy2[k, 2] * t2y + sy3[k, 2] * t3y) $
        + s4p * (sy0[k, 3] + sy1[k, 3] * t1y + sy2[k, 3] * t2y + sy3[k, 3] * t3y))
      by = (k eq 0) ? term : by + term
      if az le 0d0 then s = exp(az * ct * ct) else s = exp(az * (ct * ct - 1d0))
      term = s * (sz0[k, 0] + sz1[k, 0] * t1z + sz2[k, 0] * t2z + sz3[k, 0] * t3z + c1p $
        * (sz0[k, 1] + sz1[k, 1] * t1z + sz2[k, 1] * t2z + sz3[k, 1] * t3z) + c2p $
        * (sz0[k, 2] + sz1[k, 2] * t1z + sz2[k, 2] * t2z + sz3[k, 2] * t3z) + c3p $
        * (sz0[k, 3] + sz1[k, 3] * t1z + sz2[k, 3] * t2z + sz3[k, 3] * t3z))
      bz = (k eq 0) ? term : bz + term
    endfor
  endelse
end

;+
; Procedure:
;     spd_geopack_t96_circle
;
; Purpose:
;     Evaluate the field of circular current loops of radius RL in the
;     plane z = 0 (cylindrical geometry, complete elliptic integrals).
;     Element-wise: X, Y, Z, RL may be arrays of equal shape (RL may also be
;     a scalar). Near the loop axis (rho <= 1e-6) the limiting form is used.
;-

pro spd_geopack_t96_circle, x, y, z, rl, bx, by, bz
  compile_opt idl2

  rho2 = x * x + y * y
  rho = sqrt(rho2)
  r22 = z * z + (rho + rl) ^ 2
  r2 = sqrt(r22)
  r12 = r22 - 4d0 * rho * rl
  r32 = 0.5d0 * (r12 + r22)
  xk2 = 1d0 - r12 / r22
  ; Complete elliptic integrals K and E: the polynomial approximations of
  ; spd_geopack_loop_integrals written out (the same Horner steps as POLY),
  ; which avoids four POLY calls per evaluation.
  p = 1d0 - xk2
  dl = alog(1d0 / p)
  k = (((0.01451196212d0 * p + 0.03742563713d0) * p + 0.03590092383d0) * p + 0.09666344259d0) $
    * p + 1.38629436112d0 + dl * ((((0.00441787012d0 * p + 0.03328355346d0) * p $
    + 0.06880248576d0) * p + 0.12498593597d0) * p + 0.5d0)
  e = (((0.01736506451d0 * p + 0.04757383546d0) * p + 0.0626060122d0) * p + 0.44325141463d0) $
    * p + 1d0 + dl * p * (((0.00526449639d0 * p + 0.04069697526d0) * p + 0.09200180037d0) * p $
    + 0.2499836831d0)
  brho = z / (rho2 * r2) * (r32 / r12 * e - k)
  w = where(~(rho gt 1d-06), nw)
  if nw gt 0 then brho[w] = (!dpi * rl / r2 * (rl - rho) / r12 * z / (r32 - rho2))[w]
  bx = brho * x
  by = brho * y
  bz = (k - e * (r32 - 2d0 * rl * rl) / r12) / r2
end

;+
; Procedure:
;     spd_geopack_t96_loops4_in
;
; Purpose:
;     Positions, in the frames of the four symmetry-related loops of LOOPS4
;     (centres (xc, +-yc, +-zc), tilt THETA and azimuth PHI given by their
;     cosines and sines), as the four columns of [1,4] / [n,4] arrays.
;-

pro spd_geopack_t96_loops4_in, x, y, z, xc, yc, zc, ct, st, cp, sp, xss, yss, zss
  compile_opt idl2

  xm = x - xc
  ym = y - yc
  yp = y + yc
  zm = z - zc
  zp = z + zc
  xs = [[xm * cp + ym * sp], [xm * cp - yp * sp], [-xm * cp + yp * sp], [-xm * cp - ym * sp]]
  yss = [[ym * cp - xm * sp], [yp * cp + xm * sp], [-yp * cp - xm * sp], [-ym * cp + xm * sp]]
  zs = [[zm], [zm], [zp], [zp]]
  xss = xs * ct - zs * st
  zss = zs * ct + xs * st
end

;+
; Procedure:
;     spd_geopack_t96_loops4_out
;
; Purpose:
;     Rotate the four loop fields of LOOPS4 (columns of BXSS, BYS, BZSS)
;     back and sum them: bx = bx1 + bx2 + bx3 + bx4, etc.
;-

pro spd_geopack_t96_loops4_out, bxss, bys, bzss, ct, st, cp, sp, bx, by, bz
  compile_opt idl2

  bxs = bxss * ct + bzss * st
  bzk = bzss * ct - bxss * st
  if n_elements(bxss) eq 4 then begin
    bxs1 = bxs[0] & bxs2 = bxs[1] & bxs3 = bxs[2] & bxs4 = bxs[3]
    bys1 = bys[0] & bys2 = bys[1] & bys3 = bys[2] & bys4 = bys[3]
    bz1 = bzk[0] & bz2 = bzk[1] & bz3 = bzk[2] & bz4 = bzk[3]
  endif else begin
    bxs1 = bxs[*, 0] & bxs2 = bxs[*, 1] & bxs3 = bxs[*, 2] & bxs4 = bxs[*, 3]
    bys1 = bys[*, 0] & bys2 = bys[*, 1] & bys3 = bys[*, 2] & bys4 = bys[*, 3]
    bz1 = bzk[*, 0] & bz2 = bzk[*, 1] & bz3 = bzk[*, 2] & bz4 = bzk[*, 3]
  endelse
  bx1 = bxs1 * cp - bys1 * sp
  by1 = bxs1 * sp + bys1 * cp
  bx2 = bxs2 * cp + bys2 * sp
  by2 = -bxs2 * sp + bys2 * cp
  bx3 = -bxs3 * cp - bys3 * sp
  by3 = bxs3 * sp - bys3 * cp
  bx4 = -bxs4 * cp + bys4 * sp
  by4 = -bxs4 * sp - bys4 * cp
  bx = bx1 + bx2 + bx3 + bx4
  by = by1 + by2 + by3 + by4
  bz = bz1 + bz2 + bz3 + bz4
end

;+
; Procedure:
;     spd_geopack_t96_r2outer
;
; Purpose:
;     Assemble the region 2 field outside the plasma sheet from three crossed
;     loop pairs (CROSSLP), one loop (CIRCLE) and four loops (LOOPS4).
;     All 11 loops are evaluated by one call of the vectorized CIRCLE.
;-

pro spd_geopack_t96_r2outer, x, y, z, bx, by, bz
  compile_opt idl2
  common spd_geopack_t96_c_birk2, ax_neg, ax_pos, ay_neg, ay_pos, az_neg, az_pos, gx, gy, p6x, p6y, $
    p6z, p7x, p7x3, p7y, p7y3, p7z, p7z3, p8x, p8x4, p8y, p8y4, p8z, p8z4, pnx, pny, pnz, r2_t1, $
    r2_t2, r2_t3, r2_t4, ri_cp, ri_ct, ri_pl, ri_pn, ri_rl, ri_sp, ri_st, ro_calrow, ro_cp, ro_ct, $
    ro_pl, ro_pn, ro_rl, ro_salrow, ro_sp, ro_st, sx0, sx1, sx2, sx3, sy0, sy1, sy2, sy3, sz0, sz1, $
    sz2, sz3

  n = n_elements(x)
  pl = ro_pl
  pn = ro_pn
  ; Crossed pairs k = 0..2 at x = PN[3k], loops tilted by +-PN[3k+2].
  cal = ro_calrow
  sal = ro_salrow
  ca0 = cal[0] & ca1 = cal[1] & ca2 = cal[2]
  sa0 = sal[0] & sa1 = sal[1] & sa2 = sal[2]
  xa = x - pn[0]
  xb = x - pn[3]
  xc = x - pn[6]
  spd_geopack_t96_loops4_in, x, y, z, pn[11], pn[12], pn[13], ro_ct, ro_st, ro_cp, $
    ro_sp, xl, yl, zl
  cx = [[xa], [xa], [xb], [xb], [xc], [xc], [x - pn[9]], [xl]]
  cy = [[y * ca0 - z * sa0], [y * ca0 + z * sa0], [y * ca1 - z * sa1], [y * ca1 + z * sa1], $
    [y * ca2 - z * sa2], [y * ca2 + z * sa2], [y], [yl]]
  cz = [[y * sa0 + z * ca0], [-y * sa0 + z * ca0], [y * sa1 + z * ca1], [-y * sa1 + z * ca1], $
    [y * sa2 + z * ca2], [-y * sa2 + z * ca2], [z], [zl]]
  rl = (n eq 1) ? ro_rl : rebin(ro_rl, n, 11, /sample)
  spd_geopack_t96_circle, cx, cy, cz, rl, cbx, cby, cbz
  ; CROSSLP: bx = bx1 + bx2, by = (by1 + by2) cal + (bz1 - bz2) sal,
  ; bz = -(by1 - by2) sal + (bz1 + bz2) cal, for the three pairs at once.
  if n eq 1 then begin
    calp = cal & salp = sal
  endif else begin
    calp = rebin(cal, n, 3, /sample) & salp = rebin(sal, n, 3, /sample)
  endelse
  b1x = cbx[*, [0, 2, 4]] & b2x = cbx[*, [1, 3, 5]]
  b1y = cby[*, [0, 2, 4]] & b2y = cby[*, [1, 3, 5]]
  b1z = cbz[*, [0, 2, 4]] & b2z = cbz[*, [1, 3, 5]]
  pbx = b1x + b2x
  pby = (b1y + b2y) * calp + (b1z - b2z) * salp
  pbz = -(b1y - b2y) * salp + (b1z + b2z) * calp
  if n eq 1 then begin
    dbx1 = pbx[0] & dbx2 = pbx[1] & dbx3 = pbx[2]
    dby1 = pby[0] & dby2 = pby[1] & dby3 = pby[2]
    dbz1 = pbz[0] & dbz2 = pbz[1] & dbz3 = pbz[2]
    dbx4 = cbx[6] & dby4 = cby[6] & dbz4 = cbz[6]
  endif else begin
    dbx1 = pbx[*, 0] & dbx2 = pbx[*, 1] & dbx3 = pbx[*, 2]
    dby1 = pby[*, 0] & dby2 = pby[*, 1] & dby3 = pby[*, 2]
    dbz1 = pbz[*, 0] & dbz2 = pbz[*, 1] & dbz3 = pbz[*, 2]
    dbx4 = cbx[*, 6] & dby4 = cby[*, 6] & dbz4 = cbz[*, 6]
  endelse
  spd_geopack_t96_loops4_out, cbx[*, 7:10], cby[*, 7:10], cbz[*, 7:10], ro_ct, ro_st, $
    ro_cp, ro_sp, dbx5, dby5, dbz5
  bx = pl[0] * dbx1 + pl[1] * dbx2 + pl[2] * dbx3 + pl[3] * dbx4 + pl[4] * dbx5
  by = pl[0] * dby1 + pl[1] * dby2 + pl[2] * dby3 + pl[3] * dby4 + pl[4] * dby5
  bz = pl[0] * dbz1 + pl[1] * dbz2 + pl[2] * dbz3 + pl[3] * dbz4 + pl[4] * dbz5
end

;+
; Procedure:
;     spd_geopack_t96_dipdistr
;
; Purpose:
;     Evaluate the field of a line of dipoles along the magnetic axis
;     (MODE 0: distribution falling off with distance, 1: uniform).
;     Element-wise.
;-

pro spd_geopack_t96_dipdistr, x, y, z, mode, bx, by, bz
  compile_opt idl2

  x2 = x * x
  rho2 = x2 + y * y
  r2 = rho2 + z * z
  r3 = r2 * sqrt(r2)
  if mode eq 0d0 then begin
    bx = z / rho2 ^ 2 * (r2 * (y * y - x2) - rho2 * x2) / r3
    by = -x * y * z / rho2 ^ 2 * (2d0 * r2 + rho2) / r3
    bz = x / r3
  endif else begin
    bx = z / rho2 ^ 2 * (y * y - x2)
    by = -2d0 * x * y * z / rho2 ^ 2
    bz = x / rho2
  endelse
end

;+
; Procedure:
;     spd_geopack_t96_r2inner
;
; Purpose:
;     Sum the conical harmonics (BCONIC, azimuthal orders 1..5), four
;     current loops (LOOPS4) and two dipole lines (DIPDISTR) of inner
;     region 2. Element-wise in the points.
;-

pro spd_geopack_t96_r2inner, x, y, z, bx, by, bz
  compile_opt idl2
  common spd_geopack_t96_c_birk2, ax_neg, ax_pos, ay_neg, ay_pos, az_neg, az_pos, gx, gy, p6x, p6y, $
    p6z, p7x, p7x3, p7y, p7y3, p7z, p7z3, p8x, p8x4, p8y, p8y4, p8z, p8z4, pnx, pny, pnz, r2_t1, $
    r2_t2, r2_t3, r2_t4, ri_cp, ri_ct, ri_pl, ri_pn, ri_rl, ri_sp, ri_st, ro_calrow, ro_cp, ro_ct, $
    ro_pl, ro_pn, ro_rl, ro_salrow, ro_sp, ro_st, sx0, sx1, sx2, sx3, sy0, sy1, sy2, sy3, sz0, sz1, $
    sz2, sz3

  pl = ri_pl
  pn = ri_pn
  ; Conical harmonics (BCONIC), summed with their amplitudes in order.
  ro2 = x * x + y * y
  ro = sqrt(ro2)
  cf = x / ro
  sf = y / ro
  cfm1 = 1d0
  sfm1 = 0d0
  r2 = ro2 + z ^ 2
  r = sqrt(r2)
  c = z / r
  s = ro / r
  ch = sqrt(0.5d0 * (1d0 + c))
  sh = sqrt(0.5d0 * (1d0 - c))
  tnhm1 = 1d0
  cnhm1 = 1d0
  tnh = sh / ch
  cnh = 1d0 / tnh
  for m = 0, 4 do begin
    m1 = m + 1d0
    cfm = cfm1 * cf - sfm1 * sf
    sfm = cfm1 * sf + sfm1 * cf
    cfm1 = cfm
    sfm1 = sfm
    tnhm = tnhm1 * tnh
    cnhm = cnhm1 * cnh
    bt = m1 * cfm / (r * s) * (tnhm + cnhm)
    bf = -0.5d0 * m1 * sfm / r * (tnhm1 / ch ^ 2 - cnhm1 / sh ^ 2)
    tnhm1 = tnhm
    cnhm1 = cnhm
    cbx = bt * c * cf - bf * sf
    cby = bt * c * sf + bf * cf
    cbz = -bt * s
    if m eq 0 then begin
      bx = pl[0] * cbx
      by = pl[0] * cby
      bz = pl[0] * cbz
    endif else begin
      bx = bx + pl[m] * cbx
      by = by + pl[m] * cby
      bz = bz + pl[m] * cbz
    endelse
  endfor
  ; Four loops.
  n = n_elements(x)
  spd_geopack_t96_loops4_in, x, y, z, pn[0], pn[1], pn[2], ri_ct, ri_st, ri_cp, ri_sp, $
    xl, yl, zl
  rl = (n eq 1) ? ri_rl : rebin(ri_rl, n, 4, /sample)
  spd_geopack_t96_circle, xl, yl, zl, rl, lbx, lby, lbz
  spd_geopack_t96_loops4_out, lbx, lby, lbz, ri_ct, ri_st, ri_cp, ri_sp, dbx8, dby8, dbz8
  spd_geopack_t96_dipdistr, x - pn[6], y, z, 0d0, dbx6, dby6, dbz6
  spd_geopack_t96_dipdistr, x - pn[7], y, z, 1d0, dbx7, dby7, dbz7
  bx = bx + pl[5] * dbx6 + pl[6] * dbx7 + pl[7] * dbx8
  by = by + pl[5] * dby6 + pl[6] * dby7 + pl[7] * dby8
  bz = bz + pl[5] * dbz6 + pl[6] * dbz7 + pl[7] * dbz8
end

;+
; Function:
;     spd_geopack_t96_tksi
;
; Purpose:
;     Compute the smooth weight between adjacent region 2 field solutions.
;     Element-wise; the cases are applied with WHERE masks.
;-

function spd_geopack_t96_tksi, xksi, xks0, dxksi
  compile_opt idl2

  offset = xksi - xks0
  ; Use symmetry about the centre to match the polynomial at both layer edges.
  edge = (dxksi - abs(offset)) ^ 3
  weight = 1.5d0 * edge / (2d0 * dxksi ^ 3 + edge)
  res = 1d0 - weight
  w = where(offset lt 0d0, nw)
  if nw gt 0 then res[w] = weight[w]
  w = where(offset le -dxksi, nw)
  if nw gt 0 then res[w] = 0d0
  w = where(offset ge dxksi, nw)
  if nw gt 0 then res[w] = 1d0
  w = where(~finite(xksi), nw)
  if nw gt 0 then res[w] = !values.d_nan
  return, res
end

;+
; Procedure:
;     spd_geopack_t96_r2_birk
;
; Purpose:
;     Blend the inner, sheet and outer fields of the region 2 current in
;     solar-magnetic coordinates according to XKSI, and rotate to GSM.
;     SPS, CPS: sine and cosine of the tilt.
;
;     Each representation is evaluated only for the points that use it
;     (classes 1: outer, 2: outer/sheet blend, 3: sheet, 4: sheet/inner
;     blend, 5: inner, by the same comparisons as the original).
;-

pro spd_geopack_t96_r2_birk, x, y, z, sps, cps, bx, by, bz
  compile_opt idl2
  common spd_geopack_t96_c_birk2, ax_neg, ax_pos, ay_neg, ay_pos, az_neg, az_pos, gx, gy, p6x, p6y, $
    p6z, p7x, p7x3, p7y, p7y3, p7z, p7z3, p8x, p8x4, p8y, p8y4, p8z, p8z4, pnx, pny, pnz, r2_t1, $
    r2_t2, r2_t3, r2_t4, ri_cp, ri_ct, ri_pl, ri_pn, ri_rl, ri_sp, ri_st, ro_calrow, ro_cp, ro_ct, $
    ro_pl, ro_pn, ro_rl, ro_salrow, ro_sp, ro_st, sx0, sx1, sx2, sx3, sy0, sy1, sy2, sy3, sz0, sz1, $
    sz2, sz3

  delarg = 0.03d0
  delarg1 = 0.015d0
  n = n_elements(x)
  xsm = x * cps - z * sps
  zsm = z * cps + x * sps
  ; Select or blend the exterior, sheet and inner region 2 representations.
  xks = spd_geopack_t96_xksi(xsm, y, zsm)
  if n eq 1 then begin
    ; One point: the original branches.
    if xks lt r2_t1 then begin
      spd_geopack_t96_r2outer, xsm, y, zsm, bxsm, by, bzsm
      bxsm = bxsm * (-0.02d0) & by = by * (-0.02d0) & bzsm = bzsm * (-0.02d0)
    endif else if xks lt r2_t2 then begin
      f2 = -0.02d0 * spd_geopack_t96_tksi(xks, -delarg, delarg1)
      f1 = -0.02d0 - f2
      spd_geopack_t96_r2outer, xsm, y, zsm, bxsm1, by1, bzsm1
      spd_geopack_t96_r2sheet, xsm, y, zsm, xks, bxsm2, by2, bzsm2
      bxsm = bxsm1 * f1 + bxsm2 * f2
      by = by1 * f1 + by2 * f2
      bzsm = bzsm1 * f1 + bzsm2 * f2
    endif else if xks lt r2_t3 then begin
      spd_geopack_t96_r2sheet, xsm, y, zsm, xks, bxsm, by, bzsm
      bxsm = bxsm * (-0.02d0) & by = by * (-0.02d0) & bzsm = bzsm * (-0.02d0)
    endif else if xks lt r2_t4 then begin
      f1 = -0.02d0 * spd_geopack_t96_tksi(xks, delarg, delarg1)
      f2 = -0.02d0 - f1
      spd_geopack_t96_r2inner, xsm, y, zsm, bxsm1, by1, bzsm1
      spd_geopack_t96_r2sheet, xsm, y, zsm, xks, bxsm2, by2, bzsm2
      bxsm = bxsm1 * f1 + bxsm2 * f2
      by = by1 * f1 + by2 * f2
      bzsm = bzsm1 * f1 + bzsm2 * f2
    endif else begin
      spd_geopack_t96_r2inner, xsm, y, zsm, bxsm, by, bzsm
      bxsm = bxsm * (-0.02d0) & by = by * (-0.02d0) & bzsm = bzsm * (-0.02d0)
    endelse
    bx = bxsm * cps + bzsm * sps
    bz = bzsm * cps - bxsm * sps
    return
  endif
  cls = replicate(5, n)
  w = where(xks lt r2_t4, nw) & if nw gt 0 then cls[w] = 4
  w = where(xks lt r2_t3, nw) & if nw gt 0 then cls[w] = 3
  w = where(xks lt r2_t2, nw) & if nw gt 0 then cls[w] = 2
  w = where(xks lt r2_t1, nw) & if nw gt 0 then cls[w] = 1
  zero = dblarr(n)
  bxsm = zero & by = zero & bzsm = zero
  ox = zero & oy = zero & oz = zero
  shx = zero & shy = zero & shz = zero
  ix = zero & iy = zero & iz = zero
  io = where(cls le 2, no)
  if no eq n then begin
    spd_geopack_t96_r2outer, xsm, y, zsm, ox, oy, oz
  endif else if no gt 0 then begin
    spd_geopack_t96_r2outer, spd_geopack_t96_pick(xsm, io), spd_geopack_t96_pick(y, io), $
      spd_geopack_t96_pick(zsm, io), a, b, c
    ox[io] = a & oy[io] = b & oz[io] = c
  endif
  is = where(cls ge 2 and cls le 4, ns)
  if ns eq n then begin
    spd_geopack_t96_r2sheet, xsm, y, zsm, xks, shx, shy, shz
  endif else if ns gt 0 then begin
    spd_geopack_t96_r2sheet, spd_geopack_t96_pick(xsm, is), spd_geopack_t96_pick(y, is), $
      spd_geopack_t96_pick(zsm, is), spd_geopack_t96_pick(xks, is), a, b, c
    shx[is] = a & shy[is] = b & shz[is] = c
  endif
  ii = where(cls ge 4, ni)
  if ni eq n then begin
    spd_geopack_t96_r2inner, xsm, y, zsm, ix, iy, iz
  endif else if ni gt 0 then begin
    spd_geopack_t96_r2inner, spd_geopack_t96_pick(xsm, ii), spd_geopack_t96_pick(y, ii), $
      spd_geopack_t96_pick(zsm, ii), a, b, c
    ix[ii] = a & iy[ii] = b & iz[ii] = c
  endif
  w = where(cls eq 1, nw)
  if nw gt 0 then begin
    bxsm[w] = ox[w] * (-0.02d0) & by[w] = oy[w] * (-0.02d0) & bzsm[w] = oz[w] * (-0.02d0)
  endif
  w = where(cls eq 2, nw)
  if nw gt 0 then begin
    f2 = -0.02d0 * spd_geopack_t96_tksi(xks[w], -delarg, delarg1)
    f1 = -0.02d0 - f2
    bxsm[w] = ox[w] * f1 + shx[w] * f2
    by[w] = oy[w] * f1 + shy[w] * f2
    bzsm[w] = oz[w] * f1 + shz[w] * f2
  endif
  w = where(cls eq 3, nw)
  if nw gt 0 then begin
    bxsm[w] = shx[w] * (-0.02d0) & by[w] = shy[w] * (-0.02d0) & bzsm[w] = shz[w] * (-0.02d0)
  endif
  w = where(cls eq 4, nw)
  if nw gt 0 then begin
    f1 = -0.02d0 * spd_geopack_t96_tksi(xks[w], delarg, delarg1)
    f2 = -0.02d0 - f1
    bxsm[w] = ix[w] * f1 + shx[w] * f2
    by[w] = iy[w] * f1 + shy[w] * f2
    bzsm[w] = iz[w] * f1 + shz[w] * f2
  endif
  w = where(cls eq 5, nw)
  if nw gt 0 then begin
    bxsm[w] = ix[w] * (-0.02d0) & by[w] = iy[w] * (-0.02d0) & bzsm[w] = iz[w] * (-0.02d0)
  endif
  bx = bxsm * cps + bzsm * sps
  bz = bzsm * cps - bxsm * sps
end

;+
; Procedure:
;     spd_geopack_t96_intercon
;
; Purpose:
;     Evaluate the IMF interconnection field in the rotated GSM frame:
;     3 x 3 harmonics exp(x sqrt(p^2 + r^2)) cos/sin(y p) sin/cos(z r).
;     One point: all nine at once ([1,9] rows) and TOTAL; several points:
;     the original loop with vector arithmetic.
;-

pro spd_geopack_t96_intercon, x, y, z, bx, by, bz
  compile_opt idl2
  common spd_geopack_t96_c_intercon, ic_a, ic_arow, ic_rp, ic_rprow, ic_rr, ic_rrrow, ic_sqpr, $
    ic_sqprrow

  if n_elements(x) eq 1 then begin
    rp = ic_rprow
    rr = ic_rrrow
    sqpr = ic_sqprrow
    cypi = cos(y * rp)
    sypi = sin(y * rp)
    szrk = sin(z * rr)
    czrk = cos(z * rr)
    epr = exp(x * sqpr)
    hx = -sqpr * epr * cypi * szrk
    hy = rp * epr * sypi * szrk
    hz = -rr * epr * cypi * czrk
    a = ic_arow
    bx = total(a * hx, /double)
    by = total(a * hy, /double)
    bz = total(a * hz, /double)
  endif else begin
    bx = 0d0
    by = 0d0
    bz = 0d0
    for l = 0, 8 do begin
      rp = ic_rp[l]
      rr = ic_rr[l]
      sqpr = ic_sqpr[l]
      cypi = cos(y * rp)
      sypi = sin(y * rp)
      szrk = sin(z * rr)
      czrk = cos(z * rr)
      epr = exp(x * sqpr)
      hx = -sqpr * epr * cypi * szrk
      hy = rp * epr * sypi * szrk
      hz = -rr * epr * cypi * czrk
      bx = bx + ic_a[l] * hx
      by = by + ic_a[l] * hy
      bz = bz + ic_a[l] * hz
    endfor
  endelse
end

;+
; Procedure:
;     spd_geopack_t96_dipxyz
;
; Purpose:
;     Calculate the field tensor of unit Cartesian magnetic dipoles
;     (element-wise). The tensor is symmetric: BXY = BYX, BXZ = BZX,
;     BYZ = BZY, so only the six distinct components are returned.
;-

pro spd_geopack_t96_dipxyz, x, y, z, bxx, byx, bzx, byy, bzy, bzz
  compile_opt idl2

  x2 = x * x
  y2 = y * y
  z2 = z * z
  r2 = x2 + y2 + z2
  xmr5 = 30574d0 / (r2 * r2 * sqrt(r2))
  xmr53 = 3d0 * xmr5
  bxx = xmr5 * (3d0 * x2 - r2)
  byx = xmr53 * x * y
  bzx = xmr53 * x * z
  byy = xmr5 * (3d0 * y2 - r2)
  bzy = xmr53 * y * z
  bzz = xmr5 * (3d0 * z2 - r2)
end

;+
; Procedure:
;     spd_geopack_t96_dipshld
;
; Purpose:
;     Calculate the shielding field of the tilted geodipole: cylindrical
;     harmonics perpendicular (CYLHARM, weight cos(tilt)) and parallel
;     (CYLHAR1, weight sin(tilt)) to the dipole axis. The twelve radial
;     harmonics are evaluated as one array (one Bessel call per order).
;-

pro spd_geopack_t96_dipshld, x, y, z, sps, cps, bx, by, bz
  compile_opt idl2
  common spd_geopack_t96_c_dipshld, ds_div, ds_w

  n = n_elements(x)
  rho = sqrt(y * y + z * z)
  sinfi = z / rho
  cosfi = y / rho
  w = where(rho lt 1d-08, nw)
  if nw gt 0 then begin
    sinfi[w] = 1d0
    cosfi[w] = 0d0
    rho[w] = 1d-08
  endif
  sinfi2 = sinfi * sinfi
  si2co2 = sinfi2 - cosfi * cosfi
  if n eq 1 then begin
    sdim = 0
    rhoe = rho & xe = x & div = ds_div & wa = ds_w
    sf3 = sinfi & cf3 = cosfi & sf23 = sinfi2 & s2c3 = si2co2
  endif else begin
    sdim = 2
    rhoe = rebin(rho, n, 12, /sample) & xe = rebin(x, n, 12, /sample)
    div = rebin(ds_div, n, 12, /sample) & wa = rebin(ds_w, n, 12, /sample)
    sf3 = rebin(sinfi, n, 3, /sample) & cf3 = rebin(cosfi, n, 3, /sample)
    sf23 = rebin(sinfi2, n, 3, /sample) & s2c3 = rebin(si2co2, n, 3, /sample)
  endelse
  ; Columns 0-5: CYLHARM (A1), 6-11: CYLHAR1 (A2); within each, harmonics
  ; 0-2 have the low and 3-5 the high radial form.
  dzeta = rhoe / div
  xksi = xe / div
  j0 = beselj(dzeta, 0, /double)
  j1 = beselj(dzeta, 1, /double)
  weight = wa * exp(xksi)

  ; CYLHARM.
  dz = dzeta[*, 0:2] & xk = xksi[*, 0:2] & a0 = j0[*, 0:2] & a1 = j1[*, 0:2]
  ratio = a1 / dz
  fxl = -a1 * sf3
  fyl = (2d0 * ratio - a0) * sf3 * cf3
  fzl = ratio * s2c3 - a0 * sf23
  dz = dzeta[*, 3:5] & xk = xksi[*, 3:5] & a0 = j0[*, 3:5] & a1 = j1[*, 3:5]
  ratio = a1 / dz
  br = (xk * a0 - (dz ^ 2 + xk - 1d0) * ratio) * sf3
  bp = (a0 + ratio * (xk - 1d0)) * cf3
  fxh = (dz * a0 + xk * a1) * sf3
  fyh = br * cf3 - bp * sf3
  fzh = br * sf3 + bp * cf3
  wt = weight[*, 0:5]
  hx = total(wt * [[fxl], [fxh]], sdim, /double)
  hy = total(wt * [[fyl], [fyh]], sdim, /double)
  hz = total(wt * [[fzl], [fzh]], sdim, /double)

  ; CYLHAR1.
  fxl = -j0[*, 6:8]
  radl = j1[*, 6:8]
  dz = dzeta[*, 9:11] & xk = xksi[*, 9:11] & a0 = j0[*, 9:11] & a1 = j1[*, 9:11]
  fxh = dz * a1 - a0 * (xk + 1d0)
  radh = dz * a0 + xk * a1
  wt = weight[*, 6:11]
  fx = total(wt * [[fxl], [fxh]], sdim, /double)
  fbr = total(wt * [[radl], [radh]], sdim, /double)
  fy = fbr * cosfi
  fz = fbr * sinfi

  bx = hx * cps + fx * sps
  by = hy * cps + fy * sps
  bz = hz * cps + fz * sps
end

;+
; Procedure:
;     spd_geopack_t96_dipole
;
; Purpose:
;     Return the tilted geodipole used in magnetopause matching
;     (element-wise; SPS, CPS are the sine and cosine of the tilt).
;-

pro spd_geopack_t96_dipole, sps, cps, x, y, z, bx, by, bz
  compile_opt idl2

  p = x ^ 2
  u = z ^ 2
  v = 3d0 * z * x
  t = y ^ 2
  q = 30574d0 / sqrt(p + t + u) ^ 5
  bx = q * ((t + u - 2d0 * p) * sps - v * cps)
  by = -3d0 * y * q * (x * sps + z * cps)
  bz = q * ((p + t - 2d0 * u) * cps - v * sps)
end

;+
; Procedure:
;     spd_geopack_t96_diploop1
;
; Purpose:
;     Region 1 high-latitude basis (DIPLOOP1): 12 tilt-hinged dipole pairs
;     (two orientations each, columns 0-23), a crossed loop pair (24) and a
;     single loop (25), combined with the amplitudes C1.
;
; Inputs:
;     X, Y, Z: GSM positions; SPS: sine of the tilt.
;
; Outputs:
;     BX, BY, BZ: the region 1 field d # c1 at every point.
;
; Optimization: one point evaluates all 12 dipole pairs as [1,12] rows,
; several points loop over the 12 sources with vector arithmetic; the
; three loops are evaluated by one call of the vectorized CIRCLE.
;-

pro spd_geopack_t96_diploop1, x, y, z, sps, bx, by, bz
  compile_opt idl2
  common spd_geopack_t96_c_birk1, b1_c1, b1_c2, b1_dtetdn, b1_q, b1_tnoonn, b1_tnoons, cd_dx, $
    cd_ix5, cd_ix9, cd_m1row, cd_mrow, cd_xd9, cd_xd9row, cd_yd9, cd_yd9row, cd_zd5, cd_zd5row, $
    cd_zd9, cd_zd9row, dl_c, dl_crow, dl_nz, dl_r, dl_rrow, dl_sx, dl_sxrow, dl_yd, dl_ydrow, $
    dl_zero, dl_zi, idx12, idx5, o1_c, o1_r, o2_c, o2_r, o_cal, o_rl3, o_sal, o_xc0, o_xc1, cd_g9, $
    cd_g5, cd_s92, cd_s93, cd_s94, cd_s52, cd_ih1, cd_ones74

  n = n_elements(x)
  q = b1_q
  ; Each column stores the GSM field of one source with unit amplitude.
  d = dblarr(3, n, 26)
  niter = (n eq 1) ? 1 : 12
  for i = 0, niter - 1 do begin
    if n eq 1 then begin
      source_x = dl_sxrow & yd = dl_ydrow & rs = dl_rrow & cs = dl_crow & col = idx12
    endif else begin
      source_x = dl_sx[i] & yd = dl_yd[i] & rs = dl_r[i] & cs = dl_c[i] & col = i
    endelse
    spsas = sps / rs * cs / q
    cpsas = sqrt(1d0 - spsas ^ 2)
    xd = source_x * cpsas
    zd = -source_x * spsas
    dxp = x - xd
    dzp = z - zd
    spd_geopack_t96_dipxyz, dxp, y - yd, dzp, bxx1, byx1, bzx1, byy1, bzy1, bzz1
    spd_geopack_t96_dipxyz, dxp, y + yd, dzp, bxx2, byx2, bzx2, byy2, bzy2, bzz2
    ; The mirror dipole is not used where |yd| <= 1e-10.
    if n eq 1 then begin
      if dl_nz gt 0 then begin
        bxx2[dl_zi] = 0d0 & byx2[dl_zi] = 0d0 & bzx2[dl_zi] = 0d0
        bzy2[dl_zi] = 0d0 & bzz2[dl_zi] = 0d0
      endif
    endif else if dl_zero[i] then begin
      bxx2 = 0d0 & byx2 = 0d0 & bzx2 = 0d0 & bzy2 = 0d0 & bzz2 = 0d0
    endif
    d[0, *, col] = bzx1 + bzx2
    d[1, *, col] = bzy1 + bzy2
    d[2, *, col] = bzz1 + bzz2
    d[0, *, col + 12] = (bxx1 + bxx2) * sps
    d[1, *, col + 12] = (byx1 + byx2) * sps
    d[2, *, col + 12] = (bzx1 + bzx2) * sps
  endfor
  ; Crossed loop pair (CROSSLP) and single loop (CIRCLE) in hinged frames.
  spsas1 = sps / o1_r * o1_c / q
  cpsas1 = sqrt(1d0 - spsas1 ^ 2)
  xoct1 = x * cpsas1 - z * spsas1
  zoct1 = x * spsas1 + z * cpsas1
  spsas2 = sps / o2_r * o2_c / q
  cpsas2 = sqrt(1d0 - spsas2 ^ 2)
  xoct2 = x * cpsas2 - z * spsas2 - o_xc1
  zoct2 = x * spsas2 + z * cpsas2
  cal = o_cal
  sal = o_sal
  xa = xoct1 - o_xc0
  cx = [[xa], [xa], [xoct2]]
  cy = [[y * cal - zoct1 * sal], [y * cal + zoct1 * sal], [y]]
  cz = [[y * sal + zoct1 * cal], [-y * sal + zoct1 * cal], [zoct2]]
  rl = (n eq 1) ? o_rl3 : rebin(o_rl3, n, 3, /sample)
  spd_geopack_t96_circle, cx, cy, cz, rl, cbx, cby, cbz
  if n eq 1 then begin
    bx1 = cbx[0] & by1 = cby[0] & bz1 = cbz[0]
    bx2 = cbx[1] & by2 = cby[1] & bz2 = cbz[1]
    bx3 = cbx[2] & by3 = cby[2] & bz3 = cbz[2]
  endif else begin
    bx1 = cbx[*, 0] & by1 = cby[*, 0] & bz1 = cbz[*, 0]
    bx2 = cbx[*, 1] & by2 = cby[*, 1] & bz2 = cbz[*, 1]
    bx3 = cbx[*, 2] & by3 = cby[*, 2] & bz3 = cbz[*, 2]
  endelse
  bxoct1 = bx1 + bx2
  byoct1 = (by1 + by2) * cal + (bz1 - bz2) * sal
  bzoct1 = -(by1 - by2) * sal + (bz1 + bz2) * cal
  d[0, *, 24] = bxoct1 * cpsas1 + bzoct1 * spsas1
  d[1, *, 24] = byoct1
  d[2, *, 24] = -bxoct1 * spsas1 + bzoct1 * cpsas1
  d[0, *, 25] = bx3 * cpsas2 + bz3 * spsas2
  d[1, *, 25] = by3
  d[2, *, 25] = -bx3 * spsas2 + bz3 * cpsas2
  f = spd_geopack_t96_matvec(d, b1_c1)
  if n eq 1 then begin
    bx = f[0] & by = f[1] & bz = f[2]
  endif else begin
    bx = f[0:*:3] & by = f[1:*:3] & bz = f[2:*:3]
  endelse
end

;+
; Procedure:
;     spd_geopack_t96_condip1
;
; Purpose:
;     Region 1 low-latitude basis (CONDIP1): conical harmonics of orders
;     1..5 (columns 0-4), 9 dipole quadruplets (5-58) and 5 dipole pairs
;     (59-78) in solar-magnetic coordinates, combined with the amplitudes C2.
;
; Inputs:
;     X, Y, Z: GSM positions; SPS, CPS: sine and cosine of the tilt.
;
; Outputs:
;     BX, BY, BZ: the region 1 field d # c2 at every point.
;
; Optimization: one point evaluates the five harmonics as [1,5] rows and
; all 46 dipoles in one call, and forms the 74 dipole columns with gather
; indices and sign tables (same member order as the original sums);
; several points loop over the harmonics and dipoles with vector arithmetic.
;-

pro spd_geopack_t96_condip1, x, y, z, sps, cps, bx, by, bz
  compile_opt idl2
  common spd_geopack_t96_c_birk1, b1_c1, b1_c2, b1_dtetdn, b1_q, b1_tnoonn, b1_tnoons, cd_dx, $
    cd_ix5, cd_ix9, cd_m1row, cd_mrow, cd_xd9, cd_xd9row, cd_yd9, cd_yd9row, cd_zd5, cd_zd5row, $
    cd_zd9, cd_zd9row, dl_c, dl_crow, dl_nz, dl_r, dl_rrow, dl_sx, dl_sxrow, dl_yd, dl_ydrow, $
    dl_zero, dl_zi, idx12, idx5, o1_c, o1_r, o2_c, o2_r, o_cal, o_rl3, o_sal, o_xc0, o_xc1, cd_g9, $
    cd_g5, cd_s92, cd_s93, cd_s94, cd_s52, cd_ih1, cd_ones74

  n = n_elements(x)
  one = n eq 1
  ; Each column stores the GSM field of one source with unit amplitude.
  d = dblarr(3, n, 79)
  xsm = x * cps - z * sps - cd_dx
  zsm = z * cps + x * sps
  ro2 = xsm * xsm + y * y
  ro = sqrt(ro2)
  cf0 = xsm / ro
  sf0 = y / ro
  cf1 = cf0 * cf0 - sf0 * sf0
  sf1 = 2d0 * sf0 * cf0
  cf2 = cf1 * cf0 - sf1 * sf0
  sf2 = sf1 * cf0 + cf1 * sf0
  cf3 = cf2 * cf0 - sf2 * sf0
  sf3 = sf2 * cf0 + cf2 * sf0
  cf4 = cf3 * cf0 - sf3 * sf0
  sf4 = sf3 * cf0 + cf3 * sf0
  cfa = [[cf0], [cf1], [cf2], [cf3], [cf4]]
  sfa = [[sf0], [sf1], [sf2], [sf3], [sf4]]
  r2 = ro2 + zsm ^ 2
  r = sqrt(r2)
  c = zsm / r
  s = ro / r
  ch = sqrt(0.5d0 * (1d0 + c))
  sh = sqrt(0.5d0 * (1d0 - c))
  tnh = sh / ch
  cnh = 1d0 / tnh
  ; Conical harmonics, all five orders at once for one point.
  for mm = 0, one ? 0 : 4 do begin
    if one then begin
      m = cd_mrow & m1 = cd_m1row & cfm = cfa & sfm = sfa & col = idx5
    endif else begin
      m = mm & m1 = mm + 1d0 & cfm = cfa[*, mm] & sfm = sfa[*, mm] & col = mm
    endelse
    bt = m1 * cfm / (r * s) * (tnh ^ m1 + cnh ^ m1)
    bf = -0.5d0 * m1 * sfm / r * (tnh ^ m / ch ^ 2 - cnh ^ m / sh ^ 2)
    bxsm = bt * c * cf0 - bf * sf0
    by = bt * c * sf0 + bf * cf0
    bzsm = -bt * s
    d[0, *, col] = bxsm * cps + bzsm * sps
    d[1, *, col] = by
    d[2, *, col] = -bxsm * sps + bzsm * cps
  endfor
  xsm = x * cps - z * sps
  zsm = z * cps + x * sps
  if one then begin
    ; One point: the 36 quadruplet dipoles and the 10 pair dipoles in one
    ; evaluation, then the member sums of all 74 columns (see
    ; spd_geopack_t96_init) and the rotation to GSM.
    xm = xsm - cd_xd9row
    ym = y - cd_yd9row
    yp = y + cd_yd9row
    zm = zsm - cd_zd9row
    zp = zsm + cd_zd9row
    x5 = replicate(xsm, 1, 5)
    y5 = replicate(y, 1, 5)
    spd_geopack_t96_dipxyz, [[xm], [xm], [xm], [xm], [x5], [x5]], [[ym], [yp], [ym], [yp], [y5], [y5]], $
      [[zm], [zm], [zp], [zp], [zsm - cd_zd5row], [zsm + cd_zd5row]], bxx, byx, bzx, byy, bzy, bzz
    all6 = [[bxx], [byx], [bzx], [byy], [bzy], [bzz]]
    u = all6[cd_g9]
    a9 = u[*, 0, *] + cd_s92 * u[*, 1, *] + cd_s93 * u[*, 2, *] + cd_s94 * u[*, 3, *]
    u = all6[cd_g5]
    a5 = u[*, 0, *] + cd_s52 * u[*, 1, *]
    a = [a9, a5]
    ax = a[*, 0, 0]
    az = a[*, 0, 1]
    spsf = cd_ones74
    spsf[cd_ih1] = sps
    d[0, *, 5:78] = spsf * (ax * cps + az * sps)
    d[1, *, 5:78] = spsf * a[*, 0, 2]
    d[2, *, 5:78] = spsf * (az * cps - ax * sps)
    f = reform(d, 3, 79) # b1_c2
    bx = f[0] & by = f[1] & bz = f[2]
    return
  endif
  ; Several points: dipole quadruplets at (xd, +-yd, +-zd).
  for i = 0, 8 do begin
    xd = cd_xd9[i] & yd = cd_yd9[i] & zd = cd_zd9[i] & ix = cd_ix9[i]
    xm = xsm - xd
    ym = y - yd
    yp = y + yd
    zm = zsm - zd
    zp = zsm + zd
    ; bx?x = bxx, by?x = byx, bz?x = bzx; bx?y = byx, by?y = byy, bz?y = bzy;
    ; bx?z = bzx, by?z = bzy, bz?z = bzz.
    spd_geopack_t96_dipxyz, xm, ym, zm, bxx1, byx1, bzx1, byy1, bzy1, bzz1
    spd_geopack_t96_dipxyz, xm, yp, zm, bxx2, byx2, bzx2, byy2, bzy2, bzz2
    spd_geopack_t96_dipxyz, xm, ym, zp, bxx3, byx3, bzx3, byy3, bzy3, bzz3
    spd_geopack_t96_dipxyz, xm, yp, zp, bxx4, byx4, bzx4, byy4, bzy4, bzz4
    iy = ix + 1
    iz = iy + 1
    ax = bxx1 + bxx2 - bxx3 - bxx4
    az = bzx1 + bzx2 - bzx3 - bzx4
    d[0, *, ix] = ax * cps + az * sps
    d[1, *, ix] = byx1 + byx2 - byx3 - byx4
    d[2, *, ix] = az * cps - ax * sps
    ax = byx1 - byx2 - byx3 + byx4
    az = bzy1 - bzy2 - bzy3 + bzy4
    d[0, *, iy] = ax * cps + az * sps
    d[1, *, iy] = byy1 - byy2 - byy3 + byy4
    d[2, *, iy] = az * cps - ax * sps
    ax = bzx1 + bzx2 + bzx3 + bzx4
    az = bzz1 + bzz2 + bzz3 + bzz4
    d[0, *, iz] = ax * cps + az * sps
    d[1, *, iz] = bzy1 + bzy2 + bzy3 + bzy4
    d[2, *, iz] = az * cps - ax * sps
    ax = bxx1 + bxx2 + bxx3 + bxx4
    az = bzx1 + bzx2 + bzx3 + bzx4
    d[0, *, ix + 27] = sps * (ax * cps + az * sps)
    d[1, *, ix + 27] = sps * (byx1 + byx2 + byx3 + byx4)
    d[2, *, ix + 27] = sps * (az * cps - ax * sps)
    ax = byx1 - byx2 + byx3 - byx4
    az = bzy1 - bzy2 + bzy3 - bzy4
    d[0, *, iy + 27] = sps * (ax * cps + az * sps)
    d[1, *, iy + 27] = sps * (byy1 - byy2 + byy3 - byy4)
    d[2, *, iy + 27] = sps * (az * cps - ax * sps)
    ax = bzx1 + bzx2 - bzx3 - bzx4
    az = bzz1 + bzz2 - bzz3 - bzz4
    d[0, *, iz + 27] = sps * (ax * cps + az * sps)
    d[1, *, iz + 27] = sps * (bzy1 + bzy2 - bzy3 - bzy4)
    d[2, *, iz + 27] = sps * (az * cps - ax * sps)
  endfor
  ; Dipole pairs on the z axis at +-zd.
  for i = 0, 4 do begin
    zd = cd_zd5[i] & ix = cd_ix5[i]
    spd_geopack_t96_dipxyz, xsm, y, zsm - zd, bxx1, byx1, bzx1, byy1, bzy1, bzz1
    spd_geopack_t96_dipxyz, xsm, y, zsm + zd, bxx2, byx2, bzx2, byy2, bzy2, bzz2
    iz = ix + 1
    ax = bxx1 - bxx2
    az = bzx1 - bzx2
    d[0, *, ix] = ax * cps + az * sps
    d[1, *, ix] = byx1 - byx2
    d[2, *, ix] = az * cps - ax * sps
    ax = bzx1 + bzx2
    az = bzz1 + bzz2
    d[0, *, iz] = ax * cps + az * sps
    d[1, *, iz] = bzy1 + bzy2
    d[2, *, iz] = az * cps - ax * sps
    ax = bxx1 + bxx2
    az = bzx1 + bzx2
    d[0, *, ix + 10] = sps * (ax * cps + az * sps)
    d[1, *, ix + 10] = sps * (byx1 + byx2)
    d[2, *, ix + 10] = sps * (az * cps - ax * sps)
    ax = bzx1 - bzx2
    az = bzz1 - bzz2
    d[0, *, iz + 10] = sps * (ax * cps + az * sps)
    d[1, *, iz + 10] = sps * (bzy1 - bzy2)
    d[2, *, iz + 10] = sps * (az * cps - ax * sps)
  endfor
  f = spd_geopack_t96_matvec(d, b1_c2)
  bx = f[0:*:3] & by = f[1:*:3] & bz = f[2:*:3]
end

;+
; Procedure:
;     spd_geopack_t96_birk1tot_02
;
; Purpose:
;     Region 1 Birkeland current field without its shielding: the
;     high-latitude (DIPLOOP1) and low-latitude (CONDIP1) representations,
;     interpolated along the field line across the boundary layers around
;     the region 1 colatitude (LOC 3: northern, LOC 4: southern layer).
;
; Inputs:
;     X, Y, Z: GSM positions; SPS, CPS: sine and cosine of the tilt.
;
; Optimization: each basis is evaluated once for all points that need it
; (LOC 1 and the layer end points for DIPLOOP1, LOC 2 and the other layer
; end points for CONDIP1).
;-

pro spd_geopack_t96_birk1tot_02, x, y, z, sps, cps, bx, by, bz
  compile_opt idl2
  common spd_geopack_t96_c_birk1, b1_c1, b1_c2, b1_dtetdn, b1_q, b1_tnoonn, b1_tnoons, cd_dx, $
    cd_ix5, cd_ix9, cd_m1row, cd_mrow, cd_xd9, cd_xd9row, cd_yd9, cd_yd9row, cd_zd5, cd_zd5row, $
    cd_zd9, cd_zd9row, dl_c, dl_crow, dl_nz, dl_r, dl_rrow, dl_sx, dl_sxrow, dl_yd, dl_ydrow, $
    dl_zero, dl_zi, idx12, idx5, o1_c, o1_r, o2_c, o2_r, o_cal, o_rl3, o_sal, o_xc0, o_xc1, cd_g9, $
    cd_g5, cd_s92, cd_s93, cd_s94, cd_s52, cd_ih1, cd_ones74

  n = n_elements(x)
  rh = 9d0
  dr2 = 16d0
  dtet0 = 0.034906d0
  tnoonn = b1_tnoonn
  tnoons = b1_tnoons
  dtetdn = b1_dtetdn
  y_squared = y * y
  r2 = x * x + y_squared + z * z
  r = sqrt(r2)
  r3 = r * r2
  rmrh = r - rh
  rprh = r + rh
  sqm = sqrt(rmrh ^ 2 + dr2)
  sqp = sqrt(rprh ^ 2 + dr2)
  c = sqp - sqm
  q = b1_q
  ; Position in the hinged (tilt-bent) frame and its dipole-line colatitude.
  spsas = sps / r * c / q
  cpsas = sqrt(1d0 - spsas ^ 2)
  xas = x * cpsas - z * spsas
  zas = x * spsas + z * cpsas
  pas = atan(y, xas)
  w = where(~(xas ne 0d0 or y ne 0d0), nw)
  if nw gt 0 then pas[w] = 0d0
  tas = atan(sqrt(xas * xas + y_squared), zas)
  stas = sin(tas)
  f = stas / (stas ^ 6 * (1d0 - r3) + r3) ^ 0.1666666667d0
  tet0 = asin(f)
  w = where(tas gt 1.5707963d0, nw)
  if nw gt 0 then tet0[w] = !dpi - tet0[w]
  dtet = dtetdn * sin(pas * 0.5d0) ^ 2
  tetr1n = tnoonn + dtet
  tetr1s = tnoons - dtet
  ; LOC 1: high latitude, 2: low latitude, 3 and 4: northern and southern
  ; boundary layers (later tests override earlier ones, as in the original).
  if n eq 1 then begin
    loc = 0
    if tet0 lt tetr1n - dtet0 or tet0 gt tetr1s + dtet0 then loc = 1
    if tet0 gt tetr1n + dtet0 and tet0 lt tetr1s - dtet0 then loc = 2
    if tet0 ge tetr1n - dtet0 and tet0 le tetr1n + dtet0 then loc = 3
    if tet0 ge tetr1s - dtet0 and tet0 le tetr1s + dtet0 then loc = 4
    if loc eq 1 then begin
      spd_geopack_t96_diploop1, x, y, z, sps, bx, by, bz
      return
    endif
    if loc eq 2 then begin
      spd_geopack_t96_condip1, x, y, z, sps, cps, bx, by, bz
      return
    endif
  endif else begin
    loc = intarr(n)
    w = where(tet0 lt tetr1n - dtet0 or tet0 gt tetr1s + dtet0, nw)
    if nw gt 0 then loc[w] = 1
    w = where(tet0 gt tetr1n + dtet0 and tet0 lt tetr1s - dtet0, nw)
    if nw gt 0 then loc[w] = 2
    w = where(tet0 ge tetr1n - dtet0 and tet0 le tetr1n + dtet0, nw)
    if nw gt 0 then loc[w] = 3
    w = where(tet0 ge tetr1s - dtet0 and tet0 le tetr1s + dtet0, nw)
    if nw gt 0 then loc[w] = 4
  endelse
  if min(loc) eq 0 then message, 'Invalid parameters in spd_geopack_t96_birk1tot_02.'

  ; Positions where DIPLOOP1 (dx, dy, dz) and CONDIP1 (qx, qy, qz) are needed.
  dxp = x & dyp = y & dzp = z
  qxp = x & qyp = y & qzp = z
  ib = where(loc ge 3, nb)
  if nb gt 0 then begin
    ; Layer end points 1 and 2 on the field line through the point.
    rb = spd_geopack_t96_pick(r, ib)
    r3b = spd_geopack_t96_pick(r3, ib)
    pasb = spd_geopack_t96_pick(pas, ib)
    cpsb = spd_geopack_t96_pick(cpsas, ib)
    spsb = spd_geopack_t96_pick(spsas, ib)
    locb = spd_geopack_t96_pick(loc, ib)
    tetr = spd_geopack_t96_pick(tetr1n, ib)
    w4 = where(locb eq 4, n4)
    if n4 gt 0 then begin
      tetrs = spd_geopack_t96_pick(tetr1s, ib)
      tetr[w4] = tetrs[w4]
    endif
    t01 = tetr - dtet0
    t02 = tetr + dtet0
    sqr = sqrt(rb)
    st01as = sqr / (r3b + 1d0 / sin(t01) ^ 6 - 1d0) ^ 0.1666666667d0
    st02as = sqr / (r3b + 1d0 / sin(t02) ^ 6 - 1d0) ^ 0.1666666667d0
    ct01as = sqrt(1d0 - st01as ^ 2)
    ct02as = sqrt(1d0 - st02as ^ 2)
    ; Southern layer: the end points lie below the equator.
    if n4 gt 0 then begin
      ct01as[w4] = -ct01as[w4]
      ct02as[w4] = -ct02as[w4]
    endif
    xas1 = rb * st01as * cos(pasb)
    y1 = rb * st01as * sin(pasb)
    zas1 = rb * ct01as
    x1 = xas1 * cpsb + zas1 * spsb
    z1 = -xas1 * spsb + zas1 * cpsb
    xas2 = rb * st02as * cos(pasb)
    y2 = rb * st02as * sin(pasb)
    zas2 = rb * ct02as
    x2 = xas2 * cpsb + zas2 * spsb
    z2 = -xas2 * spsb + zas2 * cpsb
    xb = spd_geopack_t96_pick(x, ib)
    yb = spd_geopack_t96_pick(y, ib)
    zb = spd_geopack_t96_pick(z, ib)
    ss = sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2 + (z2 - z1) ^ 2)
    ds = sqrt((xb - x1) ^ 2 + (yb - y1) ^ 2 + (zb - z1) ^ 2)
    frac = ds / ss
    ; LOC 3: DIPLOOP1 at end point 1, CONDIP1 at end point 2; LOC 4: reverse.
    w3 = where(locb eq 3, n3)
    if n3 gt 0 then begin
      dxp[ib[w3]] = x1[w3] & dyp[ib[w3]] = y1[w3] & dzp[ib[w3]] = z1[w3]
      qxp[ib[w3]] = x2[w3] & qyp[ib[w3]] = y2[w3] & qzp[ib[w3]] = z2[w3]
    endif
    if n4 gt 0 then begin
      dxp[ib[w4]] = x2[w4] & dyp[ib[w4]] = y2[w4] & dzp[ib[w4]] = z2[w4]
      qxp[ib[w4]] = x1[w4] & qyp[ib[w4]] = y1[w4] & qzp[ib[w4]] = z1[w4]
    endif
  endif

  zero = (n eq 1) ? 0d0 : dblarr(n)
  fdx = zero & fdy = zero & fdz = zero
  fcx = zero & fcy = zero & fcz = zero
  id = where(loc ne 2, nd)
  if nd eq n then begin
    spd_geopack_t96_diploop1, dxp, dyp, dzp, sps, fdx, fdy, fdz
  endif else if nd gt 0 then begin
    spd_geopack_t96_diploop1, spd_geopack_t96_pick(dxp, id), spd_geopack_t96_pick(dyp, id), $
      spd_geopack_t96_pick(dzp, id), spd_geopack_t96_pick(sps, id), a, b, cz
    fdx[id] = a & fdy[id] = b & fdz[id] = cz
  endif
  ic = where(loc ne 1, nc)
  if nc eq n then begin
    spd_geopack_t96_condip1, qxp, qyp, qzp, sps, cps, fcx, fcy, fcz
  endif else if nc gt 0 then begin
    spd_geopack_t96_condip1, spd_geopack_t96_pick(qxp, ic), spd_geopack_t96_pick(qyp, ic), $
      spd_geopack_t96_pick(qzp, ic), spd_geopack_t96_pick(sps, ic), spd_geopack_t96_pick(cps, ic), $
      a, b, cz
    fcx[ic] = a & fcy[ic] = b & fcz[ic] = cz
  endif

  bx = zero & by = zero & bz = zero
  w = where(loc eq 1, nw)
  if nw gt 0 then begin
    bx[w] = fdx[w] & by[w] = fdy[w] & bz[w] = fdz[w]
  endif
  w = where(loc eq 2, nw)
  if nw gt 0 then begin
    bx[w] = fcx[w] & by[w] = fcy[w] & bz[w] = fcz[w]
  endif
  if nb gt 0 then begin
    ; Field at end point 1 (b1) and end point 2 (b2), linear in arc length.
    b1x = spd_geopack_t96_pick(fdx, ib) & b1y = spd_geopack_t96_pick(fdy, ib)
    b1z = spd_geopack_t96_pick(fdz, ib)
    b2x = spd_geopack_t96_pick(fcx, ib) & b2y = spd_geopack_t96_pick(fcy, ib)
    b2z = spd_geopack_t96_pick(fcz, ib)
    if n4 gt 0 then begin
      t = b1x[w4] & b1x[w4] = b2x[w4] & b2x[w4] = t
      t = b1y[w4] & b1y[w4] = b2y[w4] & b2y[w4] = t
      t = b1z[w4] & b1z[w4] = b2z[w4] & b2z[w4] = t
    endif
    bx[ib] = b1x * (1d0 - frac) + b2x * frac
    by[ib] = b1y * (1d0 - frac) + b2y * frac
    bz[ib] = b1z * (1d0 - frac) + b2z * frac
  endif
end

;+
; Procedure:
;     spd_geopack_t96_internal
;
; Purpose:
;     Sum of the T96 magnetospheric current systems inside the magnetopause
;     (dipole shielding, ring current, tail modes 2 and 3, region 1 and
;     region 2 Birkeland currents with their shielding fields, and the IMF
;     interconnection field), at the pressure-scaled positions XX, YY, ZZ.
;     All inputs are per-point vectors or shared scalars.
;-

pro spd_geopack_t96_internal, xx, yy, zz, sps, cps, xappa, xappa3, ys, zs, ct, st, rcampl, $
  tampl2, tampl3, b1ampl, b2ampl, rimfampl, fx, fy, fz
  compile_opt idl2

  n = n_elements(xx)
  ; Tilt cosine of TAILRC96 (from the sine) and of the other systems (cos).
  cpsa = sqrt(1d0 - sps ^ 2)
  spd_geopack_t96_dipshld, xx, yy, zz, sps, cps, cfx, cfy, cfz
  ; All five Cartesian shielding fields.
  spd_geopack_t96_shields, xx, yy, zz, sps, cpsa, cps, shx, shy, shz
  if n eq 1 then begin
    arcx = shx[0] & arcy = shy[0] & arcz = shz[0]
    at2x = shx[1] & at2y = shy[1] & at2z = shz[1]
    at3x = shx[2] & at3y = shy[2] & at3z = shz[2]
    b1sx = shx[3] & b1sy = shy[3] & b1sz = shz[3]
    b2sx = shx[4] & b2sy = shy[4] & b2sz = shz[4]
  endif else begin
    arcx = shx[*, 0] & arcy = shy[*, 0] & arcz = shz[*, 0]
    at2x = shx[*, 1] & at2y = shy[*, 1] & at2z = shz[*, 1]
    at3x = shx[*, 2] & at3y = shy[*, 2] & at3z = shz[*, 2]
    b1sx = shx[*, 3] & b1sy = shy[*, 3] & b1sz = shz[*, 3]
    b2sx = shx[*, 4] & b2sy = shy[*, 4] & b2sz = shz[*, 4]
  endelse
  ; Ring current and the two tail modes (TAILRC96), plus their shields.
  spd_geopack_t96_tailrc96, sps, xx, yy, zz, rcx, rcy, rcz, t2x, t2y, t2z, t3x, t3z
  bxrc = arcx + rcx
  byrc = arcy + rcy
  bzrc = arcz + rcz
  bxt2 = at2x + t2x
  byt2 = at2y + t2y
  bzt2 = at2z + t2z
  bxt3 = at3x + t3x
  byt3 = at3y
  bzt3 = at3z + t3z
  ; Region 1 plus its shielding field (BIRK1SHLD of T96_01).
  spd_geopack_t96_birk1tot_02, xx, yy, zz, sps, cps, r1x, r1y, r1z
  r1x = r1x + b1sx
  r1y = r1y + b1sy
  r1z = r1z + b1sz
  ; Region 2 Birkeland field plus its shielding field (BIRK2TOT_02 and BIRK2SHL of T96_01).
  spd_geopack_t96_r2_birk, xx, yy, zz, sps, cps, hx, hy, hz
  r2x = b2sx + hx
  r2y = b2sy + hy
  r2z = b2sz + hz
  spd_geopack_t96_intercon, xx, ys * xappa, zs * xappa, rimfx, rimfys, rimfzs
  rimfy = rimfys * ct + rimfzs * st
  rimfz = rimfzs * ct - rimfys * st
  fx = cfx * xappa3 + rcampl * bxrc + tampl2 * bxt2 + tampl3 * bxt3 + b1ampl * r1x + b2ampl * r2x + $
    rimfampl * rimfx
  fy = cfy * xappa3 + rcampl * byrc + tampl2 * byt2 + tampl3 * byt3 + b1ampl * r1y + b2ampl * r2y + $
    rimfampl * rimfy
  fz = cfz * xappa3 + rcampl * bzrc + tampl2 * bzt2 + tampl3 * bzt3 + b1ampl * r1z + b2ampl * r2z + $
    rimfampl * rimfz
end

;+
; Procedure:
;     spd_geopack_t96_field
;
; Purpose:
;     External magnetic field of the T96 model (T96_01) at one GSM position
;     or at many positions in one call.
;
; Calling Sequence:
;     spd_geopack_t96_field, parmod, x, y, z, bx, by, bz, ps=ps
;
; Inputs:
;     parmod: Pdyn (nPa), Dst (nT), IMF By and Bz (nT): a 10-element vector
;         shared by all points, or an [n,10] array with one row per point.
;     x, y, z: GSM position (Earth radii): scalars or n-element vectors.
;
; Outputs:
;     bx, by, bz: External field (nT), one value per point.
;
; Keywords:
;     ps: Dipole tilt (radians), default 0: a scalar shared by all points or
;         an n-element vector.
;
;     The result for every point is bit for bit the result of a one-point
;     call with that point's position, tilt and parameters.
;
; References:
;     Tsyganenko, N. A. (1995), J. Geophys. Res., 100, 5599.
;     Tsyganenko, N. A., and D. P. Stern (1996), J. Geophys. Res., 101, 27187.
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
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_t96_field.pro $
;-

pro spd_geopack_t96_field, parmod, x, y, z, bx, by, bz, ps=ps
  compile_opt idl2
  common spd_geopack_t96_cache, cc
  common spd_geopack_t96_c_main, t96a

  if n_elements(cc) eq 0 then spd_geopack_t96_init
  if n_elements(ps) eq 0 then ps = 0d0
  n = n_elements(x)
  ; Many points are evaluated in chunks, which bounds the memory of the
  ; [n,k] work arrays (every point is independent of the others).
  nchunk = 2000L
  if n gt nchunk then begin
    bx = dblarr(n) & by = dblarr(n) & bz = dblarr(n)
    for i0 = 0L, n - 1, nchunk do begin
      i1 = (i0 + nchunk - 1) < (n - 1)
      pc = (n_elements(parmod) eq 10) ? parmod : parmod[i0:i1, *]
      psc = (n_elements(ps) eq 1) ? ps : ps[i0:i1]
      spd_geopack_t96_field, pc, x[i0:i1], y[i0:i1], z[i0:i1], cbx, cby, cbz, ps=psc
      bx[i0:i1] = cbx & by[i0:i1] = cby & bz[i0:i1] = cbz
    endfor
    return
  endif
  ; One point is evaluated with true scalars.
  if n eq 1 then begin
    xv = x[0] & yv = y[0] & zv = z[0]
  endif else begin
    xv = x & yv = y & zv = z
  endelse
  psv = (n_elements(ps) eq 1) ? ps[0] : ps
  if n_elements(parmod) eq 10 then begin
    pdyn = parmod[0] & dst = parmod[1] & byimf = parmod[2] & bzimf = parmod[3]
  endif else begin
    pdyn = parmod[*, 0] & dst = parmod[*, 1] & byimf = parmod[*, 2] & bzimf = parmod[*, 3]
  endelse
  pdyn0 = 2d0
  eps10 = 3630.7d0
  a = t96a
  am0 = 70d0
  s0 = 1.08d0
  x00 = 5.48d0
  dsig = 0.005d0
  delimfx = 20d0
  delimfy = 10d0
  sps = sin(psv)
  cps = cos(psv)
  ; Amplitudes of the current systems from Pdyn, Dst and the IMF.
  depr = 0.8d0 * dst - 13d0 * sqrt(pdyn)
  bt = sqrt(byimf ^ 2 + bzimf ^ 2)
  ; IMF clock angle in [0, 2 pi), 0 for zero transverse IMF.
  if n_elements(byimf) eq 1 then begin
    if byimf eq 0d0 and bzimf eq 0d0 then begin
      theta = 0d0
    endif else begin
      theta = atan(byimf, bzimf)
      if theta lt 0d0 then theta += 2d0 * !dpi
    endelse
  endif else begin
    theta = atan(byimf, bzimf)
    w = where(theta lt 0d0, nw)
    if nw gt 0 then theta[w] = theta[w] + 2d0 * !dpi
    w = where(byimf eq 0d0 and bzimf eq 0d0, nw)
    if nw gt 0 then theta[w] = 0d0
  endelse
  ct = cos(theta)
  st = sin(theta)
  eps = 718.5d0 * sqrt(pdyn) * bt * sin(theta / 2d0)
  facteps = eps / eps10 - 1d0
  factpd = sqrt(pdyn / pdyn0) - 1d0
  rcampl = -a[0] * depr
  tampl2 = a[1] + a[2] * factpd + a[3] * facteps
  tampl3 = a[4] + a[5] * factpd
  b1ampl = a[6] + a[7] * facteps
  b2ampl = 20d0 * b1ampl
  reconn = a[8]
  ; Pressure scales the size of the magnetosphere.
  xappa = (pdyn / pdyn0) ^ 0.14d0
  xappa3 = xappa ^ 3
  ys = yv * ct - zv * st
  zs = zv * ct + yv * st
  factimf = exp(xv / delimfx - (ys / delimfy) ^ 2)
  oimfx = 0d0
  oimfy = reconn * byimf * factimf
  oimfz = reconn * bzimf * factimf
  rimfampl = reconn * bt
  xx = xv * xappa
  yy = yv * xappa
  zz = zv * xappa
  x0 = x00 / xappa
  am = am0 / xappa
  rho2 = yv * yv + zv * zv
  asq = am ^ 2
  xmxm = am + xv - x0
  if n eq 1 then begin
    if xmxm lt 0d0 then xmxm = 0d0
  endif else begin
    w = where(xmxm lt 0d0, nw)
    if nw gt 0 then xmxm[w] = 0d0
  endelse
  axx0 = xmxm ^ 2
  aro = asq + rho2
  ; Sigma distinguishes the interior, magnetopause layer and solar wind.
  sigma = sqrt((aro + axx0 + sqrt((aro + axx0) ^ 2 - 4d0 * asq * axx0)) / (2d0 * asq))

  if n eq 1 then begin
    ; One point: the original branches.
    if sigma lt s0 + dsig then begin
      spd_geopack_t96_internal, xx, yy, zz, sps, cps, xappa, xappa3, ys, zs, ct, st, rcampl, $
        tampl2, tampl3, b1ampl, b2ampl, rimfampl, fx, fy, fz
      if sigma lt s0 - dsig then begin
        bx = fx
        by = fy
        bz = fz
      endif else begin
        fint = 0.5d0 * (1d0 - (sigma - s0) / dsig)
        fext = 0.5d0 * (1d0 + (sigma - s0) / dsig)
        spd_geopack_t96_dipole, sps, cps, xv, yv, zv, qx, qy, qz
        bx = (fx + qx) * fint + oimfx * fext - qx
        by = (fy + qy) * fint + oimfy * fext - qy
        bz = (fz + qz) * fint + oimfz * fext - qz
      endelse
    endif else begin
      spd_geopack_t96_dipole, sps, cps, xv, yv, zv, qx, qy, qz
      bx = oimfx - qx
      by = oimfy - qy
      bz = oimfz - qz
    endelse
    return
  endif
  zero = dblarr(n)
  bx = zero & by = zero & bz = zero
  ; Magnetospheric field where sigma < s0 + dsig.
  iin = where(sigma lt s0 + dsig, nin)
  if nin eq n then begin
    spd_geopack_t96_internal, xx, yy, zz, sps, cps, xappa, xappa3, ys, zs, ct, st, rcampl, tampl2, $
      tampl3, b1ampl, b2ampl, rimfampl, bx, by, bz
  endif else if nin gt 0 then begin
    spd_geopack_t96_internal, spd_geopack_t96_pick(xx, iin), spd_geopack_t96_pick(yy, iin), $
      spd_geopack_t96_pick(zz, iin), spd_geopack_t96_pick(sps, iin), $
      spd_geopack_t96_pick(cps, iin), spd_geopack_t96_pick(xappa, iin), $
      spd_geopack_t96_pick(xappa3, iin), spd_geopack_t96_pick(ys, iin), $
      spd_geopack_t96_pick(zs, iin), spd_geopack_t96_pick(ct, iin), $
      spd_geopack_t96_pick(st, iin), spd_geopack_t96_pick(rcampl, iin), $
      spd_geopack_t96_pick(tampl2, iin), spd_geopack_t96_pick(tampl3, iin), $
      spd_geopack_t96_pick(b1ampl, iin), spd_geopack_t96_pick(b2ampl, iin), $
      spd_geopack_t96_pick(rimfampl, iin), fx, fy, fz
    bx[iin] = fx & by[iin] = fy & bz[iin] = fz
  endif
  ; Outside the inner boundary of the magnetopause layer the dipole is
  ; subtracted: blended with the interior field in the layer, and only the
  ; penetrated IMF remains in the solar wind.
  iq = where(~(sigma lt s0 - dsig), nq)
  if nq gt 0 then begin
    if nq eq n then begin
      xq = xv & yq = yv & zq = zv & spsq = sps & cpsq = cps & sq = sigma
      oyq = oimfy & ozq = oimfz & fxq = bx & fyq = by & fzq = bz
    endif else begin
      xq = spd_geopack_t96_pick(xv, iq) & yq = spd_geopack_t96_pick(yv, iq)
      zq = spd_geopack_t96_pick(zv, iq)
      spsq = spd_geopack_t96_pick(sps, iq) & cpsq = spd_geopack_t96_pick(cps, iq)
      sq = spd_geopack_t96_pick(sigma, iq)
      oyq = spd_geopack_t96_pick(oimfy, iq) & ozq = spd_geopack_t96_pick(oimfz, iq)
      fxq = spd_geopack_t96_pick(bx, iq) & fyq = spd_geopack_t96_pick(by, iq)
      fzq = spd_geopack_t96_pick(bz, iq)
    endelse
    spd_geopack_t96_dipole, spsq, cpsq, xq, yq, zq, qx, qy, qz
    rx = oimfx - qx
    ry = oyq - qy
    rz = ozq - qz
    wl = where(sq lt s0 + dsig, nl)
    if nl gt 0 then begin
      fint = 0.5d0 * (1d0 - (sq - s0) / dsig)
      fext = 0.5d0 * (1d0 + (sq - s0) / dsig)
      rx[wl] = ((fxq + qx) * fint + oimfx * fext - qx)[wl]
      ry[wl] = ((fyq + qy) * fint + oyq * fext - qy)[wl]
      rz[wl] = ((fzq + qz) * fint + ozq * fext - qz)[wl]
    endif
    if nq eq n then begin
      bx = rx & by = ry & bz = rz
    endif else begin
      bx[iq] = rx & by[iq] = ry & bz[iq] = rz
    endelse
  endif
end
