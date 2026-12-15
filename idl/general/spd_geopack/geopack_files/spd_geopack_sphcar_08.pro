;+
; Procedure:
;     spd_geopack_sphcar_08
;
; Purpose:
;     GEOPACK-2008 name of spd_geopack_sphcar (same arguments and result).
;     Replacement for GEOPACK_SPHCAR_08 of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_sphcar_08, r, theta, phi, x, y, z, /to_rect
;     spd_geopack_sphcar_08, x, y, z, r, theta, phi, /to_sphere
;
; Keywords:
;     to_rect: Convert spherical to Cartesian.
;     to_sphere: Convert Cartesian to spherical.
;     degree: Angles are in degrees.
;     help: Print the calling sequence and return.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_sphcar_08.pro $
;-

pro spd_geopack_sphcar_08, a, b, c, d, e, f, _ref_extra = extra
  compile_opt idl2
  spd_geopack_sphcar, a, b, c, d, e, f, _extra = extra
end
