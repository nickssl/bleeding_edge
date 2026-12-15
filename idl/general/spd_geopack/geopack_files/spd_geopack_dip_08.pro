;+
; Procedure:
;     spd_geopack_dip_08
;
; Purpose:
;     Field of the centered geomagnetic dipole in GSW coordinates, using the
;     state of spd_geopack_recalc_08. Replacement for GEOPACK_DIP_08 of the
;     GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_dip_08, x, y, z, bx, by, bz
;
; Inputs:
;     x, y, z: GSW position (Earth radii).
;
; Outputs:
;     bx, by, bz: Dipole field (nT).
;
; Keywords:
;     tilt: Dipole tilt (degrees). Default: the tilt of the last RECALC_08 call.
;     epoch: CDF_EPOCH time (milliseconds), one value or one per position.
;         Each time sets the IGRF coefficients and frames for that position
;         (milliseconds included); the solar wind velocity of the last RECALC
;         call is kept. If that wind direction is parallel or antiparallel
;         to the magnetic axis at a date, the GSW tilt is undefined: without
;         TILT the field is NaN at that position of an EPOCH array, and a
;         single time raises an error. Invalid EPOCH elements, the saved
;         state after a batch and errors are handled as in spd_geopack_dip.
;     help: Print the calling sequence and return.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_dip_08.pro $
;-

pro spd_geopack_dip_08, a, b, c, d, e, f, _ref_extra = extra
  compile_opt idl2
  spd_geopack_dip, a, b, c, d, e, f, /v08, _extra = extra
end
