;+
; Procedure:
;     spd_geopack_getsymhc
;
; Purpose:
;     Pressure-corrected SYM-H index <SymHc>, the second driver of TA16.
;     Replacement for GEOPACK_GETSYMHC of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_getsymhc, symh, pdyn, symhc
;
; Inputs:
;     symh: SYM-H index (nT), five-minute samples.
;     pdyn: Solar wind dynamic pressure (nPa), same number of samples.
;
; Outputs:
;     symhc: Mean of 0.8 SymH - 13 sqrt(Pdyn) over seven samples centered on
;         each sample (30 minutes). The first three and last three values
;         are zero. A nonfinite value in either input, or a negative
;         pressure, gives NaN in each full window containing that sample.
;
; Keywords:
;     help: Print the calling sequence and return.
;
; Notes:
;     TA16_RBF.f defines this driver as the sliding 30-min average centered
;     on the current time. The DLM averages the current and six preceding
;     samples, which delays the index by 15 minutes.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_getsymhc.pro $
;-

pro spd_geopack_getsymhc, symh, pdyn, symhc, help=help
  compile_opt idl2
  if keyword_set(help) then begin
    print, 'spd_geopack_getsymhc, symh, pdyn, symhc'
    return
  endif
  n = spd_geopack_index_input(symh, pdyn)
  index = reform(double(symh), n)
  pressure = reform(double(pdyn), n)
  ; A nonfinite input or a negative pressure makes the sample missing (NaN);
  ; an infinite SYM-H would otherwise give infinite or NaN window sums.
  corrected = replicate(!values.d_nan, n)
  usable = spd_geopack_finite_double(index) and spd_geopack_finite_double(pressure, /nonnegative)
  good = where(usable, n_good)
  if n_good gt 0 then corrected[good] = 0.8d0 * index[good] - 13d0 * sqrt(pressure[good])
  symhc = dblarr(n)
  if n lt 7L then return
  ; CONVOL centers the seven-sample kernel and leaves three entries at each end zero.
  symhc = convol(corrected, replicate(1d0, 7), 7d0)
end
