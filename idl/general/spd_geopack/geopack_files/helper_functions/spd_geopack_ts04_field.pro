;+
; Procedure:
;     spd_geopack_ts04_extern
;
; Purpose:
;     Combine the model current systems and blend across the magnetopause.
;
;     Inputs are scalars (one point, or parameters shared by all points) or
;     n-element arrays (one value per point). The current systems are
;     evaluated only for the points inside the magnetopause boundary layer;
;     points are selected with WHERE and each gets exactly the operations
;     of the original scalar code.
;-

pro spd_geopack_ts04_extern, iopgen, iopt, iopb, iopr, a, pdyn, dst, byimf, $
  bzimf, w1, w2, w3, w4, w5, w6, ps, x, y, z, bx, by, bz
  compile_opt idl2

  a0_a = 34.586d0
  a0_s0 = 1.196d0
  a0_x0 = 3.4397d0
  dsig = 0.005d0
  rh2 = -5.2d0
  n = n_elements(x)
  xappa = (pdyn / 2d0) ^ a[22]
  rh0 = 7.5d0
  g = 35d0
  xappa3 = xappa ^ 3
  xx = x * xappa
  yy = y * xappa
  zz = z * xappa
  sps = sin(ps)
  x0 = a0_x0 / xappa
  am = a0_a / xappa
  s0 = a0_s0
  factimf = a[19]
  oimfx = 0d0
  oimfy = byimf * factimf
  oimfz = bzimf * factimf
  r = sqrt(x ^ 2 + y ^ 2 + z ^ 2)
  ; Undo the tail warp before evaluating the magnetopause surface.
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
      pdyni = pdyn & dsti = dst & byi = byimf & bzi = bzimf & xappai = xappa & xappa3i = xappa3
      oyi = oimfy & ozi = oimfz
      w1i = w1 & w2i = w2 & w3i = w3 & w4i = w4 & w5i = w5 & w6i = w6
    endif else begin
      xi = x[ins] & yi = y[ins] & zi = z[ins] & xxi = xx[ins] & yyi = yy[ins] & zzi = zz[ins]
      sigmai = sigma[ins]
      psi = (n_elements(ps) gt 1) ? ps[ins] : ps
      pdyni = (n_elements(pdyn) gt 1) ? pdyn[ins] : pdyn
      dsti = (n_elements(dst) gt 1) ? dst[ins] : dst
      byi = (n_elements(byimf) gt 1) ? byimf[ins] : byimf
      bzi = (n_elements(bzimf) gt 1) ? bzimf[ins] : bzimf
      xappai = (n_elements(xappa) gt 1) ? xappa[ins] : xappa
      xappa3i = (n_elements(xappa3) gt 1) ? xappa3[ins] : xappa3
      oyi = (n_elements(oimfy) gt 1) ? oimfy[ins] : oimfy
      ozi = (n_elements(oimfz) gt 1) ? oimfz[ins] : oimfz
      w1i = (n_elements(w1) gt 1) ? w1[ins] : w1
      w2i = (n_elements(w2) gt 1) ? w2[ins] : w2
      w3i = (n_elements(w3) gt 1) ? w3[ins] : w3
      w4i = (n_elements(w4) gt 1) ? w4[ins] : w4
      w5i = (n_elements(w5) gt 1) ? w5[ins] : w5
      w6i = (n_elements(w6) gt 1) ? w6[ins] : w6
    endelse
    one = n_elements(dsti) eq 1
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
      ; Tail current sheet: shifts and thickness depend on Dst and W1.
      dstt = -20d0
      if one then begin
        if dsti lt dstt then begin
          dstt = dsti
        endif
      endif else begin
        dstt = replicate(dstt, n_elements(dsti))
        low = where(dsti lt -20d0, nlow)
        if nlow gt 0 then dstt[low] = dsti[low]
      endelse
      znam = abs(dstt) ^ 0.37d0
      dxshift1 = a[23] - a[24] / znam
      dxshift2 = a[25] - a[26] / znam
      d = a[35] * exp(-w1i / a[36]) + a[68]
      deltady = 4.7d0
      spd_geopack_t01_deformed, iopt, psi, xxi, yyi, zzi, rh0, g, dxshift1, dxshift2, d, $
        deltady, bxt1, byt1, bzt1, bxt2, byt2, bzt2
    endif
    ; ZNAM of the Birkeland and ring currents: |Dst|, at least 20.
    znam = abs(dsti)
    if one then begin
      if dsti ge -20d0 then begin
        znam = 20d0
      endif
    endif else begin
      high = where(dsti ge -20d0, nhigh)
      if nhigh gt 0 then znam[high] = 20d0
    endelse
    do_birk = iopgen eq 0d0 or iopgen eq 3d0
    do_rc = iopgen eq 0d0 or iopgen eq 4d0
    if do_rc then begin
      phi = a[37]
      sc_sy = a[27] * (20d0 / znam) ^ a[28] * xappai
      sc_pr = a[29] * (20d0 / znam) ^ a[30] * xappai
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
    bxr21 = 0d0
    byr21 = 0d0
    bzr21 = 0d0
    if do_birk then begin
      xkappa1 = a[31] * (znam / 20d0) ^ a[32]
      xkappa2 = a[33] * (znam / 20d0) ^ a[34]
      ; Only the first mode of each region enters T04_s.
      if merged then $
        spd_geopack_t01_birk_tot, iopb, psi, xxi, yyi, zzi, xkappa1, xkappa2, bxr11, byr11, bzr11, $
          bxr12, byr12, bzr12, bxr21, byr21, bzr21, bxr22, byr22, bzr22, /skip_mode2, $
          rc_x_sc = rc_x_sc, rc_bx = rc_bx, rc_by = rc_by, rc_bz = rc_bz $
      else spd_geopack_t01_birk_tot, iopb, psi, xxi, yyi, zzi, xkappa1, xkappa2, bxr11, byr11, bzr11, $
          bxr12, byr12, bzr12, bxr21, byr21, bzr21, bxr22, byr22, bzr22, /skip_mode2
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
    dlp1 = (pdyni / 2d0) ^ a[20]
    dlp2 = (pdyni / 2d0) ^ a[21]
    tamp1 = a[1] + a[2] * dlp1 + a[3] * a[38] * w1i / sqrt(w1i ^ 2 + a[38] ^ 2) + a[4] * dsti
    tamp2 = a[5] + a[6] * dlp2 + a[7] * a[39] * w2i / sqrt(w2i ^ 2 + a[39] ^ 2) + a[8] * dsti
    a_src = a[9] + a[10] * a[40] * w3i / sqrt(w3i ^ 2 + a[40] ^ 2) + a[11] * dsti
    a_prc = a[12] + a[13] * a[41] * w4i / sqrt(w4i ^ 2 + a[41] ^ 2) + a[14] * dsti
    a_r11 = a[15] + a[16] * a[42] * w5i / sqrt(w5i ^ 2 + a[42] ^ 2)
    a_r21 = a[17] + a[18] * a[43] * w6i / sqrt(w6i ^ 2 + a[43] ^ 2)
    bbx = a[0] * bxcf + tamp1 * bxt1 + tamp2 * bxt2 + a_src * bxsrc + a_prc * bxprc + a_r11 * bxr11 + $
      a_r21 * bxr21 + a[19] * hximf
    bby = a[0] * bycf + tamp1 * byt1 + tamp2 * byt2 + a_src * bysrc + a_prc * byprc + a_r11 * byr11 + $
      a_r21 * byr21 + a[19] * hyimf
    bbz = a[0] * bzcf + tamp1 * bzt1 + tamp2 * bzt2 + a_src * bzsrc + a_prc * bzprc + a_r11 * bzr11 + $
      a_r21 * bzr21 + a[19] * hzimf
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
;     spd_geopack_ts04_field
;
; Purpose:
;     External magnetic field of the TS04 (TS05) model (T04_s of TS04c.for)
;     at one or more GSM positions. The current systems are those of T01
;     (spd_geopack_t01_*) with the TS04 fit parameters.
;
; Calling Sequence:
;     spd_geopack_ts04_field, parmod, x, y, z, bx, by, bz, ps=ps, options=options
;
; Inputs:
;     parmod: Pdyn (nPa), Dst (nT), IMF By and Bz (nT), W1-W6: a 10-element
;         vector shared by all points, or an [n, 10] array whose row k
;         belongs to point k.
;     x, y, z: GSM position (Earth radii), scalars or n-element arrays.
;
; Outputs:
;     bx, by, bz: External field (nT), n-element arrays (scalars for
;         scalar input).
;
; Keywords:
;     ps: Dipole tilt (radians), default 0; a scalar or one value per point.
;     options: [iopgen, iopt, iopb, iopr] source selectors, default all 0;
;         shared by all points. The selection depends only on this call's
;         OPTIONS.
;
; Notes:
;     The result for each point is bitwise identical to evaluating that
;     point alone. The caller is expected to pass finite positions, tilt
;     and parameters with Pdyn > 0.
;
; References:
;     Tsyganenko, N. A., and M. I. Sitnov (2005), J. Geophys. Res., 110, A03208.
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
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_ts04_field.pro $
;-

pro spd_geopack_ts04_field, parmod, x, y, z, bx, by, bz, options=options, ps=ps
  compile_opt idl2
  common spd_geopack_ts04_t04_s_tables, table_a

  if n_elements(table_a) eq 0 then begin
    ; Shared helpers (boundary layer blend, tail unwarping) live in the
    ; file of spd_geopack_t01_dipole_01.
    resolve_routine, 'spd_geopack_t01_dipole_01', /no_recompile
    table_a = spd_geopack_model_coeff('ts04_t04_s_a', 69, /zero_based)
  endif
  a = table_a
  if n_elements(options) eq 0 then opts = lonarr(4) else opts = options
  iopgen = opts[0]
  ioptt = opts[1]
  iopb = opts[2]
  iopr = opts[3]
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
  if size(parmod, /n_dimensions) eq 2 && n gt 1 then begin
    pv = parmod
  endif else if size(parmod, /n_dimensions) eq 2 then begin
    pv = reform(parmod[0, *])
  endif else pv = parmod
  if size(pv, /n_dimensions) eq 2 then begin
    pdyn = pv[*, 0] & dst = pv[*, 1] & byimf = pv[*, 2] & bzimf = pv[*, 3]
    w1 = pv[*, 4] & w2 = pv[*, 5] & w3 = pv[*, 6] & w4 = pv[*, 7] & w5 = pv[*, 8] & w6 = pv[*, 9]
  endif else begin
    pdyn = pv[0] & dst = pv[1] & byimf = pv[2] & bzimf = pv[3]
    w1 = pv[4] & w2 = pv[5] & w3 = pv[6] & w4 = pv[7] & w5 = pv[8] & w6 = pv[9]
  endelse
  dst_ast = dst * 0.8d0 - 13d0 * sqrt(pdyn)
  spd_geopack_ts04_extern, iopgen, ioptt, iopb, iopr, a, pdyn, dst_ast, byimf, $
    bzimf, w1, w2, w3, w4, w5, w6, tilt, xv, yv, zv, bx, by, bz
end
