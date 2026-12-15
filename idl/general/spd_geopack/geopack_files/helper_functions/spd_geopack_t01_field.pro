;+
; Procedure:
;     spd_geopack_t01_extall
;
; Purpose:
;     Evaluate T01 current systems and blend across the magnetopause.
;
;     Inputs are scalars (one point, or parameters shared by all points) or
;     n-element arrays (one value per point). The current systems are
;     evaluated only for the points inside the magnetopause boundary layer
;     (sigma < s0 + dsig); the dipole is evaluated only for the points in or
;     outside the layer. Points are selected with WHERE, and every point
;     gets exactly the operations of the original scalar code.
;-

pro spd_geopack_t01_extall, iopgen, iopt, iopb, iopr, a, pdyn, dst, byimf, bzimf, $
  vbimf1, vbimf2, ps, x, y, z, bx, by, bz
  compile_opt idl2

  a0_a = 34.586d0
  a0_s0 = 1.196d0
  a0_x0 = 3.4397d0
  dsig = 0.003d0
  rh2 = -5.2d0
  n = n_elements(x)
  xappa = (pdyn / 2d0) ^ a[38]
  rh0 = a[39]
  g = a[40]
  xappa3 = xappa ^ 3
  xx = x * xappa
  yy = y * xappa
  zz = z * xappa
  sps = sin(ps)
  x0 = a0_x0 / xappa
  am = a0_a / xappa
  s0 = a0_s0
  ; IMF clock angle in (0, 2 pi], 0 for zero transverse IMF.
  if n_elements(byimf) eq 1 and n_elements(bzimf) eq 1 then begin
    if byimf eq 0d0 and bzimf eq 0d0 then begin
      theta = 0d0
    endif else begin
      theta = atan(byimf, bzimf)
      if theta le 0d0 then begin
        theta += 2d0 * !dpi
      endif
    endelse
  endif else begin
    theta = atan(byimf, bzimf)
    zero = where(byimf eq 0d0 and bzimf eq 0d0, nzero)
    if nzero gt 0 then theta[zero] = 0d0
    wrap = where(theta le 0d0 and ~(byimf eq 0d0 and bzimf eq 0d0), nwrap)
    if nwrap gt 0 then theta[wrap] += 2d0 * !dpi
  endelse
  sthetah = sin(theta / 2d0) ^ 2
  factimf = a[23] + a[24] * sthetah
  oimfx = 0d0
  oimfy = byimf * factimf
  oimfz = bzimf * factimf
  r = sqrt(x ^ 2 + y ^ 2 + z ^ 2)
  ; Undo the tail warp before computing the magnetopause distance.
  spd_geopack_t01_unwarp_iter, rh0, rh2, sps, x, z, r, xss, zss
  rho2 = y ^ 2 + zss ^ 2
  asq = am ^ 2
  xmxm = am + xss - x0
  if n eq 1 then begin
    if xmxm lt 0d0 then begin
      xmxm = 0d0
    endif
  endif else begin
    neg = where(xmxm lt 0d0, nneg)
    if nneg gt 0 then xmxm[neg] = 0d0
  endelse
  axx0 = xmxm ^ 2
  aro = asq + rho2
  ; Sigma selects the interior, boundary layer, or exterior IMF.
  sigma = sqrt((aro + axx0 + sqrt((aro + axx0) ^ 2 - 4d0 * asq * axx0)) / (2d0 * asq))
  if n gt 1 then begin
    bx = dblarr(n)
    by = dblarr(n)
    bz = dblarr(n)
  endif
  ins = where(sigma lt s0 + dsig, nin, complement = outs, ncomplement = nout)
  ; A single selected point is indexed with a scalar subscript, so that
  ; its values are scalars (a 1-element array would truncate the [1, K]
  ; arrays of the current systems).
  if nin eq 1 then ins = ins[0]
  if nin gt 0 then begin
    ; Points inside: select their positions and per-point parameters.
    if nin eq n then begin
      xi = x & yi = y & zi = z & xxi = xx & yyi = yy & zzi = zz & psi = ps & sigmai = sigma
      pdyni = pdyn & dsti = dst & byi = byimf & bzi = bzimf & vb1 = vbimf1 & vb2 = vbimf2
      xappai = xappa & xappa3i = xappa3 & sthi = sthetah & oyi = oimfy & ozi = oimfz
    endif else begin
      xi = x[ins] & yi = y[ins] & zi = z[ins] & xxi = xx[ins] & yyi = yy[ins] & zzi = zz[ins]
      sigmai = sigma[ins]
      psi = (n_elements(ps) gt 1) ? ps[ins] : ps
      pdyni = (n_elements(pdyn) gt 1) ? pdyn[ins] : pdyn
      dsti = (n_elements(dst) gt 1) ? dst[ins] : dst
      byi = (n_elements(byimf) gt 1) ? byimf[ins] : byimf
      bzi = (n_elements(bzimf) gt 1) ? bzimf[ins] : bzimf
      vb1 = (n_elements(vbimf1) gt 1) ? vbimf1[ins] : vbimf1
      vb2 = (n_elements(vbimf2) gt 1) ? vbimf2[ins] : vbimf2
      xappai = (n_elements(xappa) gt 1) ? xappa[ins] : xappa
      xappa3i = (n_elements(xappa3) gt 1) ? xappa3[ins] : xappa3
      sthi = (n_elements(sthetah) gt 1) ? sthetah[ins] : sthetah
      oyi = (n_elements(oimfy) gt 1) ? oimfy[ins] : oimfy
      ozi = (n_elements(oimfz) gt 1) ? oimfz[ins] : oimfz
    endelse
    bxcf = 0d0
    bycf = 0d0
    bzcf = 0d0
    if iopgen le 1d0 then begin
      ; Shielding field of the Earth's dipole.
      spd_geopack_t01_shlcar3x3_01, xxi, yyi, zzi, psi, cfx, cfy, cfz
      bxcf = cfx * xappa3i
      bycf = cfy * xappa3i
      bzcf = cfz * xappa3i
    endif
    bxt1 = 0d0
    byt1 = 0d0
    bzt1 = 0d0
    bxt2 = 0d0
    byt2 = 0d0
    bzt2 = 0d0
    if iopgen eq 0d0 or iopgen eq 2d0 then begin
      ; Tail current sheet (two modes), shifted in X by the IMF driver.
      dxshift1 = a[25] + a[26] * vb2
      dxshift2 = 0d0
      spd_geopack_t01_deformed, iopt, psi, xxi, yyi, zzi, rh0, g, dxshift1, dxshift2, a[27], $
        a[28], bxt1, byt1, bzt1, bxt2, byt2, bzt2
    endif
    bxr11 = 0d0
    byr11 = 0d0
    bzr11 = 0d0
    bxr12 = 0d0
    byr12 = 0d0
    bzr12 = 0d0
    bxr21 = 0d0
    byr21 = 0d0
    bzr21 = 0d0
    bxr22 = 0d0
    byr22 = 0d0
    bzr22 = 0d0
    do_birk = iopgen eq 0d0 or iopgen eq 3d0
    do_rc = iopgen eq 0d0 or iopgen eq 4d0
    if do_rc then begin
      ; Symmetric and partial ring currents, sized by Dst.
      phi = 1.5707963d0 * tanh(abs(dsti) / a[33])
      znam = abs(dsti)
      if n_elements(znam) eq 1 then begin
        if znam lt 20d0 then begin
          znam = 20d0
        endif
      endif else begin
        low = where(znam lt 20d0, nlow)
        if nlow gt 0 then znam[low] = 20d0
      endelse
      sc_sy = a[29] * (20d0 / znam) ^ a[30] * xappai
      sc_pr = a[31] * (20d0 / znam) ^ a[32] * xappai
    endif
    ; With all sources, the shielding fields of the Birkeland and ring
    ; currents are computed together (in spd_geopack_t01_birk_tot).
    merged = do_birk and do_rc and iopb eq 0d0 and iopr eq 0d0
    if merged then begin
      if n_elements(sc_sy) gt 1 then rc_x_sc = [[sc_sy - 1d0], [sc_pr - 1d0]] $
      else rc_x_sc = [sc_sy - 1d0, sc_pr - 1d0]
    endif
    bxr11 = 0d0
    byr11 = 0d0
    bzr11 = 0d0
    bxr12 = 0d0
    byr12 = 0d0
    bzr12 = 0d0
    bxr21 = 0d0
    byr21 = 0d0
    bzr21 = 0d0
    bxr22 = 0d0
    byr22 = 0d0
    bzr22 = 0d0
    if do_birk then begin
      ; Region 1 and 2 Birkeland currents, scaled by the IMF driver.
      xkappa1 = a[34] + a[35] * vb2
      xkappa2 = a[36] + a[37] * vb2
      ; T01_01 (corrected release) clips negative (Rsc-1)/RH in BIRK_1N2.
      if merged then $
        spd_geopack_t01_birk_tot, iopb, psi, xxi, yyi, zzi, xkappa1, xkappa2, bxr11, byr11, bzr11, $
          bxr12, byr12, bzr12, bxr21, byr21, bzr21, bxr22, byr22, bzr22, /r1rh_floor, $
          rc_x_sc = rc_x_sc, rc_bx = rc_bx, rc_by = rc_by, rc_bz = rc_bz $
      else spd_geopack_t01_birk_tot, iopb, psi, xxi, yyi, zzi, xkappa1, xkappa2, bxr11, byr11, bzr11, $
          bxr12, byr12, bzr12, bxr21, byr21, bzr21, bxr22, byr22, bzr22, /r1rh_floor
    endif
    bxsrc = 0d0
    bysrc = 0d0
    bzsrc = 0d0
    bxprc = 0d0
    byprc = 0d0
    bzprc = 0d0
    if do_rc then begin
      spd_geopack_t01_full_rc, iopr, psi, xxi, yyi, zzi, sc_sy, sc_pr, phi, bxsrc, bysrc, bzsrc, $
        bxprc, byprc, bzprc, rc_bx = rc_bx, rc_by = rc_by, rc_bz = rc_bz
    endif
    hximf = 0d0
    hyimf = 0d0
    hzimf = 0d0
    if iopgen eq 0d0 or iopgen eq 5d0 then begin
      hximf = 0d0
      hyimf = byi
      hzimf = bzi
    endif
    dlp1 = (pdyni / 2d0) ^ a[41]
    dlp2 = (pdyni / 2d0) ^ a[42]
    ; Weight each independent current system by its fitted driving amplitude.
    tamp1 = a[1] + a[2] * dlp1 + a[3] * vb1 + a[4] * dsti
    tamp2 = a[5] + a[6] * dlp2 + a[7] * vb1 + a[8] * dsti
    a_src = a[9] + a[10] * dsti + a[11] * sqrt(pdyni)
    a_prc = a[12] + a[13] * dsti + a[14] * sqrt(pdyni)
    a_r11 = a[15] + a[16] * vb2
    a_r12 = a[17] + a[18] * vb2
    a_r21 = a[19] + a[20] * vb2
    a_r22 = a[21] + a[22] * vb2
    bbx = a[0] * bxcf + tamp1 * bxt1 + tamp2 * bxt2 + a_src * bxsrc + a_prc * bxprc + a_r11 * bxr11 + $
      a_r12 * bxr12 + a_r21 * bxr21 + a_r22 * bxr22 + a[23] * hximf + a[24] * hximf * sthi
    bby = a[0] * bycf + tamp1 * byt1 + tamp2 * byt2 + a_src * bysrc + a_prc * byprc + a_r11 * byr11 + $
      a_r12 * byr12 + a_r21 * byr21 + a_r22 * byr22 + a[23] * hyimf + a[24] * hyimf * sthi
    bbz = a[0] * bzcf + tamp1 * bzt1 + tamp2 * bzt2 + a_src * bzsrc + a_prc * bzprc + a_r11 * bzr11 + $
      a_r12 * bzr12 + a_r21 * bzr21 + a_r22 * bzr22 + a[23] * hzimf + a[24] * hzimf * sthi
    ; Boundary layer: blend the internal field with the IMF.
    spd_geopack_t01_blend, sigmai, s0, dsig, psi, xi, yi, zi, oimfx, oyi, ozi, bbx, bby, bbz
    if n eq 1 then begin
      ; One point inside: done.
      bx = bbx
      by = bby
      bz = bbz
      return
    endif
    if nin eq n then begin
      bx[*] = bbx
      by[*] = bby
      bz[*] = bbz
    endif else begin
      bx[ins] = bbx
      by[ins] = bby
      bz[ins] = bbz
    endelse
  endif
  if nout gt 0 then begin
    ; Outside the magnetopause: IMF minus the dipole field.
    if n eq 1 then begin
      spd_geopack_t01_dipole_01, ps, x, y, z, qx, qy, qz
      bx = oimfx - qx
      by = oimfy - qy
      bz = oimfz - qz
      return
    endif
    if nout eq n then begin
      spd_geopack_t01_dipole_01, ps, x, y, z, qx, qy, qz
      bx[*] = oimfx - qx
      by[*] = oimfy - qy
      bz[*] = oimfz - qz
    endif else begin
      pso = (n_elements(ps) gt 1) ? ps[outs] : ps
      spd_geopack_t01_dipole_01, pso, x[outs], y[outs], z[outs], qx, qy, qz
      bx[outs] = oimfx - qx
      by[outs] = ((n_elements(oimfy) gt 1) ? oimfy[outs] : oimfy) - qy
      bz[outs] = ((n_elements(oimfz) gt 1) ? oimfz[outs] : oimfz) - qz
    endelse
  endif
end

;+
; Procedure:
;     spd_geopack_t01_field
;
; Purpose:
;     External magnetic field of the T01 model (T01_01) at one or more GSM
;     positions.
;
; Calling Sequence:
;     spd_geopack_t01_field, parmod, x, y, z, bx, by, bz, ps=ps
;
; Inputs:
;     parmod: Pdyn (nPa), Dst (nT), IMF By and Bz (nT), G1 and G2: a
;         10-element vector shared by all points, or an [n, 10] array whose
;         row k belongs to point k.
;     x, y, z: GSM position (Earth radii), scalars or n-element arrays.
;
; Outputs:
;     bx, by, bz: External field (nT), n-element arrays (scalars for
;         scalar input).
;
; Keywords:
;     ps: Dipole tilt (radians), default 0; a scalar or one value per point.
;
; Notes:
;     The result for each point is bitwise identical to evaluating that
;     point alone. The caller is expected to pass finite positions, tilt
;     and parameters with Pdyn > 0.
;
; References:
;     Tsyganenko, N. A. (2002), J. Geophys. Res., 107(A8), 1179 and 1176.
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
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_t01_field.pro $
;-

pro spd_geopack_t01_field, parmod, x, y, z, bbx, bby, bbz, ps=ps
  compile_opt idl2
  common spd_geopack_t01_t01_01_tables, table_a

  if n_elements(table_a) eq 0 then begin
    ; Shared helpers (boundary layer blend, tail unwarping) live in the
    ; file of spd_geopack_t01_dipole_01.
    resolve_routine, 'spd_geopack_t01_dipole_01', /no_recompile
    table_a = spd_geopack_model_coeff('t01_t01_01_a', 43, /zero_based)
  endif
  a = table_a
  n = n_elements(x)
  ; One point: use true scalars throughout (a 1-element array combined
  ; with a longer array would truncate it). n points: per-point values are
  ; n-element arrays, shared values scalars.
  if n eq 1 then begin
    xv = x[0] & yv = y[0] & zv = z[0]
  endif else begin
    xv = double(x) & yv = double(y) & zv = double(z)
  endelse
  if n_elements(ps) eq 0 then tilt = 0d0 else if n_elements(ps) eq 1 then tilt = ps[0] else tilt = ps
  per_row = size(parmod, /n_dimensions) eq 2 && n gt 1
  if per_row then begin
    pdyn = parmod[*, 0] & dst = parmod[*, 1] & byimf = parmod[*, 2] & bzimf = parmod[*, 3]
    g1 = parmod[*, 4] & g2 = parmod[*, 5]
  endif else begin
    pdyn = parmod[0] & dst = parmod[1] & byimf = parmod[2] & bzimf = parmod[3]
    g1 = parmod[4] & g2 = parmod[5]
    if size(parmod, /n_dimensions) eq 2 then begin
      pdyn = parmod[0, 0] & dst = parmod[0, 1] & byimf = parmod[0, 2] & bzimf = parmod[0, 3]
      g1 = parmod[0, 4] & g2 = parmod[0, 5]
    endif
  endelse
  dst_ast = dst * 0.8d0 - 13d0 * sqrt(pdyn)
  spd_geopack_t01_extall, 0d0, 0d0, 0d0, 0d0, a, pdyn, dst_ast, byimf, bzimf, g1, g2, $
    tilt, xv, yv, zv, bbx, bby, bbz
end
