;+
; Procedure:
;     spd_geopack_igrf_point
;
; Purpose:
;     IGRF field (radial, southward, eastward; nT) at geocentric positions
;     (Earth radii; colatitude and east longitude in radians), from the
;     Schmidt-normalized coefficients G and H of spd_geopack_igrf_coeff.
;     R, THETA and PHI are scalars or n-element arrays; the outputs have one
;     value per point.
;
; Notes:
;     The associated Legendre functions are written as sin(theta)^m times a
;     polynomial in cos(theta), which keeps the eastward field finite at the
;     poles.
;     Points are grouped by their truncation degree. Large groups are
;     summed one harmonic at a time across contiguous point vectors.
;     Term indices and Legendre coefficient slices are cached per degree.
;     G and H are gathered into term order once per coefficient set.
;     The Legendre polynomials are summed over the powers of cos(theta) in
;     ascending order with explicit products and additions, and the sums
;     over terms proceed in degree and order from the first term. A point
;     therefore gives the same bits alone and inside an array call.
;     Before December 2026 the polynomials used IDL's matrix product,
;     whose fused multiply-add rounding cannot be reproduced for many
;     points at once. Values differ from that version only in the last bits.
;
; References:
;     IAGA, International Geomagnetic Reference Field, 14th generation
;     (IGRF-14), doi:10.5281/zenodo.14218973.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_igrf_point.pro $
;-

;+
; Procedure:
;     spd_geopack_igrf_point_basis
;
; Purpose:
;     Build and keep (common block spd_geopack_igrf_basis) the term orders,
;     indices and Legendre table slices of truncation degree LIMIT.
;-
pro spd_geopack_igrf_point_basis, limit
  compile_opt idl2
  common spd_geopack_igrf_basis, polynomial, derivative, degree, order, gh_index, $
    per_limit, last_g, last_h, gathered
  last = (limit+1L)*(limit+2L)/2L - 2L
  n = degree[0:last]
  mo = order[0:last]
  powers = lindgen(limit+1)
  per_limit[limit] = ptr_new({last: last, m: mo, md: double(mo), index: gh_index[0:last], $
    n1: n+1L, n2: n+2L, mprev: (mo-1L) > 0L, powers: powers, $
    ; IDL 9.2 flags zero to an integer power at the pole. The double
    ; exponent gives the same polynomial, including its constant term.
    real_powers: double(powers), $
    q_table: polynomial[0:last, 0:limit], dq_table: derivative[0:last, 0:limit]})
end

; Sum one harmonic at a time across a large group of points. The point
; dimension is contiguous and the power tables have only LIMIT+1 columns.
pro spd_geopack_igrf_point_series, rr, th, ph, limit, gi, hi, br, bt, bf
  compile_opt idl2
  common spd_geopack_igrf_basis, polynomial, derivative, degree, order, gh_index, $
    per_limit, last_g, last_h, gathered

  count = n_elements(rr)
  sine = sin(th)
  cosine = cos(th)
  cos_power = dblarr(count, limit+1L)
  sin_power = dblarr(count, limit+1L)
  cos_m = dblarr(count, limit+1L)
  sin_m = dblarr(count, limit+1L)
  for k = 0L, limit do begin
    cos_power[*, k] = cosine^double(k)
    sin_power[*, k] = sine^double(k)
    angle = double(k)*ph
    cos_m[*, k] = cos(angle)
    sin_m[*, k] = sin(angle)
  endfor

  inv_r = 1d0/rr
  br = dblarr(count)
  bt = dblarr(count)
  bf = dblarr(count)
  term = 0L
  for n = 1L, limit do begin
    radial = inv_r^(n+2L)
    for m = 0L, n do begin
      ; Powers of each polynomial have the parity of n-m. Its derivative
      ; has the same terms with the power reduced by one.
      top = n-m
      q = 0d0
      dq = 0d0
      for k = top mod 2L, top, 2L do begin
        q += polynomial[term, k]*cos_power[*, k]
        if k gt 0L then dq += derivative[term, k-1L]*cos_power[*, k-1L]
      endfor
      polar = sin_power[*, m]
      east_basis = sin_power[*, (m-1L) > 0L]*q
      dtheta = double(m)*cosine*east_basis - sine*polar*dq
      cm = cos_m[*, m]
      sm = sin_m[*, m]
      field = radial*(gi[term]*cm + hi[term]*sm)
      br += double(n+1L)*polar*q*field
      bt += dtheta*field
      bf += double(m)*east_basis*radial*(gi[term]*sm - hi[term]*cm)
      term++
    endfor
  endfor
  bt = -bt
end

; Scalar harmonic evaluation used by field-line tracing and small groups.
pro spd_geopack_igrf_point_one, rr, th, ph, c, gi, hi, br, bt, bf
  compile_opt idl2
  nterm = (*c).last + 1L
  npow = n_elements((*c).powers)
  mo = (*c).m
  sine = sin(th)
  cosine = cos(th)
  cos_power = cosine^(*c).real_powers
  sin_power = sine^(*c).real_powers
  ck = rebin(reform(cos_power, 1, npow), nterm, npow, /sample)
  q = total((*c).q_table*ck, 2, /double)
  dq = total((*c).dq_table*ck, 2, /double)
  polar = sin_power[mo]
  east_basis = sin_power[(*c).mprev] * q
  dtheta = (*c).md*cosine*east_basis - sine*polar*dq
  angle = (*c).real_powers*ph
  cos_m = (cos(angle))[mo]
  sin_m = (sin(angle))[mo]
  radial = (1d0/rr)^(*c).n2
  field = radial*(gi*cos_m + hi*sin_m)
  br = total(double((*c).n1)*polar*q*field, /double)
  bt = -total(dtheta*field, /double)
  bf = total((*c).md*east_basis*radial*(gi*sin_m - hi*cos_m), /double)
end

pro spd_geopack_igrf_point, r, theta, phi, g, h, br, bt, bf
  compile_opt idl2
  common spd_geopack_igrf_basis, polynomial, derivative, degree, order, gh_index, $
    per_limit, last_g, last_h, gathered

  if n_elements(polynomial) eq 0 then begin
    ; Rodrigues' formula gives successive same-parity coefficients of the
    ; associated Legendre polynomial. The leading coefficient is one.
    degree = lonarr(104)
    order = lonarr(104)
    polynomial = dblarr(104, 14)
    derivative = dblarr(104, 14)
    term = 0L
    for n = 1L, 13L do begin
      for m = 0L, n do begin
        degree[term] = n
        order[term] = m
        factor = 1d0
        for k = 0L, (n-m)/2L do begin
          power = n - m - 2L*k
          polynomial[term, power] = factor
          if power gt 0 then derivative[term, power-1] = power*factor
          factor *= -double(power*(power-1)) / (2*(k+1)*(2*n-2*k-1))
        endfor
        term++
      endfor
    endfor
    gh_index = degree + 14L*order
    ; Per truncation degree (index 1-13): term orders and indices, and the
    ; table slices used below. Built on first use of each degree.
    per_limit = ptrarr(14)
  endif

  npts = n_elements(r)
  if npts eq 1 then begin
    rr = r[0]
    if ~finite(rr) then begin
      br = !values.d_nan
      bt = !values.d_nan
      bf = !values.d_nan
      return
    endif
    if rr le 0d0 then message, 'IGRF radius must be positive.'
  endif else begin
    br = replicate(!values.d_nan, npts)
    bt = br
    bf = br
    usable = where(finite(r), nusable)
    if nusable eq 0 then return
    if min(r[usable]) le 0d0 then message, 'IGRF radius must be positive.'
  endelse

  ; G and H gathered into term order (all 104 terms), redone only when a
  ; different coefficient set (another date) is passed.
  same = n_elements(last_g) gt 0
  if same then same = array_equal(g, last_g) && array_equal(h, last_h)
  if ~same then begin
    last_g = g
    last_h = h
    gathered = {g: g[gh_index], h: h[gh_index]}
  endif

  if npts eq 1 then begin
    limit = (3L + 30L/long(rr+2d0)) < 13L
    if ~ptr_valid(per_limit[limit]) then spd_geopack_igrf_point_basis, limit
    c = per_limit[limit]
    spd_geopack_igrf_point_one, rr, theta[0], phi[0], c, gathered.g[0:(*c).last], $
      gathered.h[0:(*c).last], br, bt, bf
    return
  endif
  ; GEOPACK truncates the expansion at degree 3 + 30/fix(r + 2), 13 at most
  ; (degree 10 at 2 RE).
  limits = (3L + 30L/long(r[usable]+2d0)) < 13L
  foreach limit, limits[uniq(limits, sort(limits))] do begin
    rows = usable[where(limits eq limit, m)]
    if ~ptr_valid(per_limit[limit]) then spd_geopack_igrf_point_basis, limit
    c = per_limit[limit]
    gi = gathered.g[0:(*c).last]
    hi = gathered.h[0:(*c).last]
    ; The scalar kernel avoids setting up term-by-point arrays for a few rows.
    if m le 3L then begin
      foreach row, rows do begin
        spd_geopack_igrf_point_one, r[row], theta[row], phi[row], c, gi, hi, a, b, f
        br[row] = a
        bt[row] = b
        bf[row] = f
      endforeach
      continue
    endif
    ; Evaluate a large degree group in blocks to bound the power tables.
    if m ge 128L then begin
      block_size = 4096L
      for first = 0LL, m-1L, block_size do begin
        last = (first+block_size-1L) < (m-1L)
        block = rows[first:last]
        spd_geopack_igrf_point_series, r[block], theta[block], phi[block], limit, gi, hi, a, b, f
        br[block] = a
        bt[block] = b
        bf[block] = f
      endfor
      continue
    endif
    rr = r[rows]
    th = theta[rows]
    ph = phi[rows]
    nterm = (*c).last + 1L
    npow = limit + 1L
    mo = (*c).m
    sine = sin(th)
    cosine = cos(th)
    ; Powers of cos(theta) and sin(theta): [power, point].
    cos_power = dblarr(npow, m)
    sin_power = dblarr(npow, m)
    for k = 0L, npow-1L do begin
      cos_power[k, *] = cosine^(*c).real_powers[k]
      sin_power[k, *] = sine^(*c).real_powers[k]
    endfor
    ; Legendre polynomials in cos(theta) and their derivatives per term:
    ; q[t, point] = sum over k (ascending) of q_table[t, k] * cos^k.
    q = dblarr(nterm, m)
    dq = dblarr(nterm, m)
    for k = 0L, npow-1L do begin
      ck = rebin(reform(cos_power[k, *], 1, m), nterm, m, /sample)
      q = q + rebin((*c).q_table[*, k], nterm, m, /sample)*ck
      dq = dq + rebin((*c).dq_table[*, k], nterm, m, /sample)*ck
    endfor
    ; Per-term and per-point factors expanded to [term, point].
    cos_row = rebin(reform(cosine, 1, m), nterm, m, /sample)
    sin_row = rebin(reform(sine, 1, m), nterm, m, /sample)
    m_col = rebin((*c).md, nterm, m, /sample)
    polar = sin_power[mo, *]
    east_basis = sin_power[(*c).mprev, *] * q
    dtheta = m_col*cos_row*east_basis - sin_row*polar*dq
    ; cos(m phi), sin(m phi) for each order m, gathered per term.
    angle = rebin(double((*c).powers), npow, m, /sample)*rebin(reform(ph, 1, m), npow, m, /sample)
    cos_m = (cos(angle))[mo, *]
    sin_m = (sin(angle))[mo, *]
    ; (a/r)^(n+2) with a = 1 RE.
    radial = rebin(reform(1d0/rr, 1, m), nterm, m, /sample)^rebin((*c).n2, nterm, m, /sample)
    g_col = rebin(gi, nterm, m, /sample)
    h_col = rebin(hi, nterm, m, /sample)
    field = radial*(g_col*cos_m + h_col*sin_m)
    ; Sums over the terms: radial, southward (theta) and eastward components.
    br[rows] = total(rebin(double((*c).n1), nterm, m, /sample)*polar*q*field, 1, /double)
    bt[rows] = -total(dtheta*field, 1, /double)
    bf[rows] = total(m_col*east_basis*radial*(g_col*sin_m - h_col*cos_m), 1, /double)
  endforeach
end
