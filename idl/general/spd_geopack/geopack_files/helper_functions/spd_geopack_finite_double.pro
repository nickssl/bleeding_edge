;+
; Function:
;     spd_geopack_finite_double
;
; Purpose:
;     Return a byte mask for the finite elements of a DOUBLE input, in
;     linear element order. With /NONNEGATIVE also exclude negative values.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_finite_double.pro $
;-
function spd_geopack_finite_double, values, nonnegative=nonnegative
  compile_opt idl2
  ; IDL's vector FINITE can raise a floating-point exception on NaNs.
  ; Reinterpret the DOUBLE storage as 64-bit integers. NaNs and infinities
  ; have all eleven exponent bits set, on either byte order.
  bits = long64(values, 0, n_elements(values))
  exponent = '7ff0000000000000'xll
  valid = (bits and exponent) ne exponent
  if keyword_set(nonnegative) then begin
    ; A set sign bit indicates a negative value, except for negative zero.
    valid = valid and ((bits ge 0ll) or (bits eq '8000000000000000'xll))
  endif
  return, valid
end
