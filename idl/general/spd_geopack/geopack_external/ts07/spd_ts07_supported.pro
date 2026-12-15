;+
; Function:
;     spd_ts07_supported
;
; Purpose:
;     Check availability of the TS07 field model.
;
; Notes:
;     Native support check for TS07.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/ts07/spd_ts07_supported.pro $
;-

function spd_ts07_supported
  compile_opt idl2
  if spd_igp_test() eq 0 then return,0L
  catch,error
  if error ne 0 then begin
    catch,/cancel
    message,/continue,'Native TS07 routines are unavailable: '+!error_state.msg
    return,0L
  endif
  resolve_routine,'spd_geopack_ts07',/no_recompile
  resolve_routine,'spd_geopack_ts07_loadcoef',/no_recompile
  catch,/cancel
  return,1L
end
