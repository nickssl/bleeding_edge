;+
; Function:
;     spd_igp_test
;
; Purpose:
;     Check that the requested GEOPACK procedures and official IGRF table are available.
;
; Notes:
;     Return 1 when the native IDL entry points and IGRF-14 table are available.
;     GEOPACK_2008 is retained as a compatibility keyword.
;
; Source:
;     external/IDL_GEOPACK/igp_test.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/spd_igp_test.pro $
;-

function spd_igp_test,geopack_2008=geopack_2008
  compile_opt idl2
  catch,error
  if error ne 0 then begin
    catch,/cancel
    message,/continue,'Native GEOPACK is unavailable: '+!error_state.msg
    return,0L
  endif
  resolve_routine,'spd_geopack_recalc',/no_recompile
  resolve_routine,'spd_geopack_igrf_geo',/no_recompile
  resolve_routine,'spd_geopack_trace',/no_recompile
  if keyword_set(geopack_2008) then begin
    resolve_routine,'spd_geopack_recalc_08',/no_recompile
    resolve_routine,'spd_geopack_igrf_gsw_08',/no_recompile
    resolve_routine,'spd_geopack_trace_08',/no_recompile
  endif
  base=file_dirname(routine_filepath('spd_geopack_recalc'))
  coef=filepath('coef',root_dir=base,subdirectory='helper_functions')
  if ~file_test(filepath('spd_geo_coef_igrf14.dat',root_dir=coef),/regular) then $
    message,'The official IAGA IGRF-14 coefficient table is missing.'
  catch,/cancel
  return,1L
end
