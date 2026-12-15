;+
; Procedure:
;     spd_geopack_t89_check_iopt
;
; Purpose:
;     Validate the T89 activity levels before evaluating the field or
;     launching traces. TRACE handles nonfinite levels as missing rows.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_t89_check_iopt.pro $
;-
pro spd_geopack_t89_check_iopt, iopt, allow_missing=allow_missing
  compile_opt idl2
  foreach level, iopt do begin
    if ~finite(level) then begin
      if keyword_set(allow_missing) then continue
      message, 'T89 IOPT must be finite.'
    endif
    if ~max(level eq [1d0, 2d0, 3d0, 4d0, 5d0, 6d0, 7d0]) then $
      message, 'T89 IOPT must be an integer in 1..7.'
  endforeach
end
