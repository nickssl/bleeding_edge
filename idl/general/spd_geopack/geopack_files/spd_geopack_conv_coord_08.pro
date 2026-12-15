;+
; Procedure:
;     spd_geopack_conv_coord_08
;
; Purpose:
;     Rotate Cartesian vectors between the GEOPACK-2008 frames GEO, MAG, GEI,
;     SM, GSM, GSE and GSW initialized by spd_geopack_recalc_08.
;     Replacement for GEOPACK_CONV_COORD_08 of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_conv_coord_08, x0, y0, z0, x1, y1, z1, /from_geo, /to_gsw
;
; Inputs:
;     x0, y0, z0: Vector components in the input frame. Scalars or arrays.
;
; Outputs:
;     x1, y1, z1: Vector components in the output frame.
;
; Keywords:
;     from_geo, from_mag, from_gei, from_sm, from_gsm, from_gse, from_gsw:
;         Input frame (set exactly one).
;     to_geo, to_mag, to_gei, to_sm, to_gsm, to_gse, to_gsw: Output frame
;         (set exactly one).
;     epoch: CDF_EPOCH time (milliseconds), one value or one per position.
;         Each time sets the IGRF coefficients and frames for that position
;         (milliseconds included); the solar wind velocity of the last RECALC
;         call is kept. Invalid EPOCH elements, the saved state after a batch
;         and errors are handled as in spd_geopack_conv_coord.
;     help: Print the calling sequence and return.
;
; Notes:
;     In the 2008 family SM is defined with the GSW X axis (solar wind
;     direction), as in GEOPACK-2008. GSM is accepted here as well; the DLM
;     rejects it in CONV_COORD_08.
;     GSW and SM depend on the saved solar wind direction. If that direction
;     is parallel or antiparallel to the magnetic axis at the date of an
;     EPOCH element, rows that use GSW or SM are NaN (an error for a single
;     time); conversions among GEO, MAG, GEI, GSM and GSE still work.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_conv_coord_08.pro $
;-

pro spd_geopack_conv_coord_08, a, b, c, d, e, f, _ref_extra = extra
  compile_opt idl2
  spd_geopack_conv_coord, a, b, c, d, e, f, /v08, _extra = extra
end
