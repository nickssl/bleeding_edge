;+
; Function:
;     spd_geopack_components
;
; Purpose:
;     Return an argument as a double vector of COUNT elements; a scalar (or
;     one-element array) is replicated.
;
; Calling Sequence:
;     v = spd_geopack_components(arg, count)
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_components.pro $
;-

function spd_geopack_components, values, count
  compile_opt idl2

  if n_elements(values) eq 0 then message, 'Required input is undefined.'
  if n_elements(values) eq 1 then return, replicate(double(values[0]), count)
  return, reform(double(values), count)
end
