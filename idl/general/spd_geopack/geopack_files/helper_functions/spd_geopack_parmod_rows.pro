;+
; Function:
;     spd_geopack_parmod_rows
;
; Purpose:
;     Return the number of parameter sets in a 10-element PARMOD vector
;     or an [n,10] matrix for the external model and tracing procedures.
;     A [10,1] column (accepted by the DLM) counts as one 10-element vector.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_parmod_rows.pro $
;-
function spd_geopack_parmod_rows, parmod
  compile_opt idl2
  shape = size(parmod, /dimensions)
  if n_elements(shape) eq 1 && shape[0] eq 10 then return, 1L
  if n_elements(shape) eq 2 && shape[1] eq 10 then return, shape[0]
  if n_elements(shape) eq 2 && shape[0] eq 10 && shape[1] eq 1 then return, 1L
  message, 'PARMOD must be a 10-element vector or an [n,10] matrix.'
end
