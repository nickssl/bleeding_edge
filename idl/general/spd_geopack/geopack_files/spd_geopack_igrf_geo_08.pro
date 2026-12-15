;+
; Procedure:
;     spd_geopack_igrf_geo_08
;
; Purpose:
;     IGRF-14 main field in geographic spherical components for the date of
;     spd_geopack_recalc_08. Replacement for GEOPACK_IGRF_GEO_08 of the
;     GEOPACK DLM. Arguments as spd_geopack_igrf_geo.
;
; Calling Sequence:
;     spd_geopack_igrf_geo_08, r, theta, phi, br, btheta, bphi
;
; Keywords:
;     degree: THETA and PHI are in degrees.
;     epoch: CDF_EPOCH time (milliseconds), one value or one per position.
;         Each time sets the IGRF coefficients and frames for that position
;         (milliseconds included); the solar wind velocity of the last RECALC
;         call is kept. The field does not depend on the GSW frame, so a date
;         at which the saved wind direction leaves GSW undefined still gives
;         the field. Invalid EPOCH elements, the saved state after a batch
;         and errors are handled as in spd_geopack_igrf_geo.
;     help: Print the calling sequence and return.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_igrf_geo_08.pro $
;-

pro spd_geopack_igrf_geo_08, a, b, c, d, e, f, _ref_extra = extra
  compile_opt idl2
  spd_geopack_igrf_geo, a, b, c, d, e, f, /v08, _extra = extra
end
