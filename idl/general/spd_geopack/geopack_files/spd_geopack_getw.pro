;+
; Procedure:
;     spd_geopack_getw
;
; Purpose:
;     The six solar wind history parameters W1-W6 that drive TS04 (TS05).
;     Replacement for GEOPACK_GETW of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_getw, nsw, vsw, bz, windex
;
; Inputs:
;     nsw: Solar wind proton density (cm^-3), five-minute samples.
;     vsw: Solar wind speed (km/s).
;     bz: IMF Bz in GSM (nT). All inputs have the same number of samples.
;
; Outputs:
;     windex: [n,6] array of W1-W6. The history starts at zero before the
;         first sample.
;
; Keywords:
;     help: Print the calling sequence and return.
;
; Notes:
;     W_k(t_i) = (r_k/12) sum_j S_k(t_j) exp(-r_k (t_i - t_j)/60), with t in
;     minutes, r_k in 1/hour and S_k = (1.16 N/5)^l_k (V/400)^b_k (Bs/5)^g_k,
;     Bs = max(-Bz, 0). The sum includes the current sample and earlier
;     samples in the same valid interval with r_k (t_i - t_j)/60 < 10.
;     This is the calculation of Tsyganenko's
;     Prepare_input_4.f, which produces the published TS05 driver files: the
;     density is multiplied by 1.16 (He/H = 0.04) and l, b, g and r are the
;     TS05 fit parameters A(45)-A(68) of TS04c.for (version of 24 June 2006),
;     read from coef/spd_geo_coef_index_w.dat. The DLM omits the 1.16 factor
;     and uses the rounded values of Tsyganenko and Sitnov (2005), Tables 1-3,
;     with r3 = 0.03 instead of 0.031.
;     A nonfinite input, negative density or negative speed gives six NaNs.
;     The history restarts from zero at the next valid sample. Prepare_input_4.f
;     starts each continuous data interval from zero. In DLM 11.2, a NaN
;     density or speed propagates to later samples. Fill short data gaps
;     before calling.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_getw.pro $
;-

function spd_geopack_getw_sum, driving, rate, weights, width, direct
  compile_opt idl2
  ; CONVOL is inexpensive for short windows. INVALID is outside the
  ; nonnegative driver range and avoids IDL 9.2's default NaN sentinel.
  if width le 32L || direct then begin
    return, convol(driving, weights[0:width-1L], /edge_zero, center=0, invalid=-1d0)
  endif

  ; Two adjacent half-windows have the same weights apart from the decay
  ; over HALF samples. Reuse their sums and add the oldest term for odd
  ; widths. This keeps the exact cutoff without subtracting a decayed tail.
  half = width / 2L
  last = n_elements(driving) - 1L
  sums = spd_geopack_getw_sum(driving, rate, weights, half, direct)
  sums[half:last] += exp(-rate * half) * sums[0:last-half]
  if (width mod 2L) ne 0 then begin
    lag = width - 1L
    sums[lag:last] += weights[lag] * driving[0:last-lag]
  endif
  return, sums
end

pro spd_geopack_getw, nsw, vsw, bz, windex, help=help
  compile_opt idl2
  if keyword_set(help) then begin
    print, 'spd_geopack_getw, nsw, vsw, bz, windex'
    return
  endif
  common spd_geopack_getw_coef, coef
  n = spd_geopack_index_input(nsw, vsw, bz)
  if n_elements(coef) eq 0 then begin
    ; Rows W1-W6; columns: density, speed and southward-IMF exponents, decay rate per hour.
    coef = spd_geopack_model_coeff('index_w', [4,6], /zero_based)
  endif
  density = reform(double(nsw), n)
  speed = reform(double(vsw), n)
  south = reform(double(bz), n)
  valid = spd_geopack_finite_double(density, /nonnegative) and $
    spd_geopack_finite_double(speed, /nonnegative) and spd_geopack_finite_double(south)
  ; Clear invalid samples before taking powers or comparing Bz.
  gaps = where(~valid, gap_count)
  if gap_count gt 0 then begin
    density[gaps] = 0d0
    speed[gaps] = 0d0
    south[gaps] = 0d0
  endif
  ; Prepare_input_4.f: Dennorm = DEN*1.16/5 (assumes He/H = 0.04).
  density = 1.16d0 * density / 5d0
  speed = speed / 400d0
  south = ((-south) > 0d0) / 5d0
  valid = valid and spd_geopack_finite_double(density)
  windex = replicate(!values.d_nan, n, 6)
  gaps = [-1L, where(~valid, /null), n]
  first = gaps[0:n_elements(gaps)-2L] + 1L
  last = gaps[1:*] - 1L
  ; Isolated valid samples have no history; evaluate them together.
  singles = where(first eq last, n_singles)
  if n_singles gt 0 then singles = first[singles]
  runs = where(first lt last, n_runs)
  if n_runs eq 0 && n_singles eq 0 then return
  if n_runs gt 0 then begin
    first = first[runs]
    last = last[runs]
  endif
  for j = 0L, 5L do begin
    driving = density^coef[0,j] * speed^coef[1,j] * south^coef[2,j]
    rate = coef[3,j] / 12d0
    if n_singles gt 0 then windex[singles,j] = rate * driving[singles]
    if n_runs eq 0 then continue
    ; Prepare_input_4.f includes lags strictly below ten decay times.
    width = ceil(10d0 / rate) < n
    weights = rate * exp(-rate * dindgen(width))
    ; Exceptional drivers use the direct sum so that regrouping cannot
    ; propagate an overflow into another, otherwise representable window.
    direct = 0b
    if width gt 32L then begin
      direct = ~min(spd_geopack_finite_double(driving))
      if ~direct then direct = max(driving) gt 0.5d0 * (machar(/double)).xmax
    endif
    for k = 0L, n_runs-1L do begin
      count = width < (last[k]-first[k]+1L)
      windex[first[k],j] = spd_geopack_getw_sum(driving[first[k]:last[k]], rate, weights, count, direct)
    endfor
  endfor
end
