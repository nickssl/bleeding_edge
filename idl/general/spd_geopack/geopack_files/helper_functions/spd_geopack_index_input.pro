;+
; Function:
;     spd_geopack_index_input
;
; Purpose:
;     Check that the two to four index inputs have the same number of
;     elements and return that number.
;
; Calling Sequence:
;     n = spd_geopack_index_input(a, b [, c, d])
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_index_input.pro $
;-

function spd_geopack_index_input, a, b, c, d
  compile_opt idl2
  n = n_elements(a)
  if n eq 0L then message, 'Input arrays must not be empty.'
  count = n_params()
  if count ge 2 then if n_elements(b) ne n then message, 'Array dimensions differ.'
  if count ge 3 then if n_elements(c) ne n then message, 'Array dimensions differ.'
  if count ge 4 then if n_elements(d) ne n then message, 'Array dimensions differ.'
  return, n
end
