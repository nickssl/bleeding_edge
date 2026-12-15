;+
; Function:
;     spd_geopack_value
;
; Purpose:
;     Element I of an argument as a double; a one-element argument returns
;     its only value for every I.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_value.pro $
;-

function spd_geopack_value, a, i
  compile_opt idl2
  if n_elements(a) eq 0 then message, 'Required input is undefined.'
  if n_elements(a) eq 1 then return, double(a[0])
  if i ge n_elements(a) then message, 'Incompatible input dimensions.'
  return, double(a[i])
end
