;+
; Function:
;     spd_ta16_supported
;
; Purpose:
;     Check availability of the TA16 field model.
;
; Notes:
;     Native support check for TA16.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/ta16/spd_ta16_supported.pro $
;-

function spd_ta16_supported
  compile_opt idl2
  if spd_igp_test() eq 0 then return,0L
  catch,error
  if error ne 0 then begin
    catch,/cancel
    message,/continue,'Native TA16 routines are unavailable: '+!error_state.msg
    return,0L
  endif
  resolve_routine,'spd_geopack_ta16',/no_recompile
  resolve_routine,'spd_geopack_ta16_setpath',/no_recompile
  catch,/cancel
  return,1L
end
