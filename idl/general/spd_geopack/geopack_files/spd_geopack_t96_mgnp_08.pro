;+
; Procedure:
;     spd_geopack_t96_mgnp_08
;
; Purpose:
;     GEOPACK-2008 name of spd_geopack_t96_mgnp (positions in GSW).
;     Replacement for GEOPACK_T96_MGNP_08 of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_t96_mgnp_08, xn_pd, vel, x, y, z, xm, ym, zm, dist, id
;
; Keywords:
;     help: Print the calling sequence and return.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_t96_mgnp_08.pro $
;-

pro spd_geopack_t96_mgnp_08, xn_pd, vel, x, y, z, xm, ym, zm, dist, id, help = help
  compile_opt idl2
  spd_geopack_t96_mgnp, xn_pd, vel, x, y, z, xm, ym, zm, dist, id, help = help
end
