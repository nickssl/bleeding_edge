;+
; Function:
;     spd_geopack_form
;
; Purpose:
;     Reshape a result vector to the dimensions returned by spd_geopack_dims,
;     or return a scalar when those dimensions are 0.
;
; Calling Sequence:
;     result = spd_geopack_form(values, dims)
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_form.pro $
;-

function spd_geopack_form, a, dims
  compile_opt idl2
  if (n_elements(dims) eq 1) && (dims[0] eq 0) then return, a[0]
  return, reform(a, dims)
end
