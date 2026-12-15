;+
; Function:
;     spd_geopack_dims
;
; Purpose:
;     Check that the arguments are scalars, one-element arrays or arrays with
;     a common number of elements. Return the output dimensions (0 for scalar
;     output) and, in COUNT, the number of elements.
;
; Calling Sequence:
;     dims = spd_geopack_dims(a1 [, a2, ..., a7], count=count)
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_dims.pro $
;-

function spd_geopack_dims, a, b, c, d, e, f, g, h, i, count=count
  compile_opt idl2
  n = [n_elements(a), n_elements(b), n_elements(c), n_elements(d), n_elements(e), n_elements(f), n_elements(g), n_elements(h), n_elements(i)]
  count = max(n, k)
  if count le 1 then begin
    if size(a, /n_dimensions) gt 0 then return, size(a, /dimensions)
    if size(b, /n_dimensions) gt 0 then return, size(b, /dimensions)
    if size(c, /n_dimensions) gt 0 then return, size(c, /dimensions)
    if size(d, /n_dimensions) gt 0 then return, size(d, /dimensions)
    if size(e, /n_dimensions) gt 0 then return, size(e, /dimensions)
    if size(f, /n_dimensions) gt 0 then return, size(f, /dimensions)
    if size(g, /n_dimensions) gt 0 then return, size(g, /dimensions)
    if size(h, /n_dimensions) gt 0 then return, size(h, /dimensions)
    if size(i, /n_dimensions) gt 0 then return, size(i, /dimensions)
    return, 0L
  endif
  if total((n gt 1) and (n ne count)) gt 0 then message, 'Inputs must be scalar or have equal element counts.'
  case k of
    0: return, size(a, /dimensions)
    1: return, size(b, /dimensions)
    2: return, size(c, /dimensions)
    3: return, size(d, /dimensions)
    4: return, size(e, /dimensions)
    5: return, size(f, /dimensions)
    6: return, size(g, /dimensions)
    7: return, size(h, /dimensions)
    8: return, size(i, /dimensions)
  endcase
end
