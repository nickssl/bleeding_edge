;+
; Function:
;     spd_calculate_lshell
;
; Purpose:
;     Trace the IGRF field through each GSM position and return the
;     geocentric radius at the magnetic equator, in Earth radii.
;
; Inputs:
;     GSM_RE is a [4,n] array. Each column contains Unix time in seconds
;     and GSM x, y and z in Earth radii. A single four-element vector is valid.
;
; Outputs:
;     One double per position. Missing samples and traces that do not
;     reach the equator return NaN. An unavailable package returns -1L.
;
; Keywords:
;     GEOPACK_2008 selects the 2008 field and tracer with radial solar
;     wind, for which GSW coincides with GSM.
;
; Notes:
;     This is a field-line equatorial radius. An invariant L or L* for
;     a particle would also require information about its motion.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/spd_calculate_lshell.pro $
;-

function spd_calculate_lshell, gsm_re, geopack_2008=geopack_2008
  compile_opt idl2
  if ~spd_igp_test(geopack_2008=geopack_2008) then return, -1L
  dims = size(gsm_re, /dimensions)
  if dims[0] ne 4 || size(gsm_re, /n_dimensions) gt 2 then $
    message, 'Supply [Unix time, GSM x, y, z] as a four-element vector or a [4,n] array.'

  count = n_elements(gsm_re) / 4L
  lshell = replicate(!values.d_nan, count)
  for i=0L,count-1L do begin
    if ~min(finite(gsm_re[*,i])) then continue
    pos = double(gsm_re[1:3,i])
    if total(pos^2,/double) eq 0d0 then continue
    utc = time_struct(gsm_re[0,i])
    if keyword_set(geopack_2008) then begin
      spd_geopack_recalc_08, utc.year, utc.doy, utc.hour, utc.min, utc.sec
      spd_geopack_trace_08, pos[0], pos[1], pos[2], 1, 0, x, y, z, $
        /igrf, /equator, /refine, rlim=60d0, status=status
    endif else begin
      spd_geopack_recalc, utc.year, utc.doy, utc.hour, utc.min, utc.sec
      spd_geopack_trace, pos[0], pos[1], pos[2], 1, 0, x, y, z, $
        /igrf, /equator, /refine, rlim=60d0, status=status
    endelse
    if status eq 'equator' then lshell[i] = sqrt(x^2 + y^2 + z^2)
  endfor
  return, lshell
end
