;+
; Procedure:
;     spd_geopack_bcarsp_08
;
; Purpose:
;     GEOPACK-2008 name of spd_geopack_bcarsp (same arguments and result).
;     Replacement for GEOPACK_BCARSP_08 of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_bcarsp_08, x, y, z, bx, by, bz, br, btheta, bphi
;
; Keywords:
;     help: Print the calling sequence and return.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_bcarsp_08.pro $
;-

pro spd_geopack_bcarsp_08, a, b, c, d, e, f, g, h, i, _ref_extra = extra
  compile_opt idl2
  spd_geopack_bcarsp, a, b, c, d, e, f, g, h, i, _extra = extra
end
