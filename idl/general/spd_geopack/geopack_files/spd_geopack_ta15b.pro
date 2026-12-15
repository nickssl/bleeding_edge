;+
; Procedure:
;     spd_geopack_ta15b
;
; Purpose:
;     External magnetic field of the TA15B model.
;     Replacement for GEOPACK_TA15B of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_ta15b, parmod, x, y, z, bx, by, bz
;
; Inputs:
;     parmod: 10-element parameter array, or [n,10] with one row per position.
;         Elements 0-3: Pdyn (nPa), IMF By (nT), IMF Bz (nT) and the B-index
;         (see spd_geopack_getb), IMF averaged over the 30 minutes before.
;     x, y, z: Position (Earth radii), GSM (or GSW with the 2008 family).
;         Scalars or arrays.
;
; Outputs:
;     bx, by, bz: External field (nT), with the dimensions of the inputs.
;
; Keywords:
;     tilt: Dipole tilt (degrees). Default: the tilt of the last RECALC or
;         RECALC_08 call (or of EPOCH).
;     epoch: CDF_EPOCH time (milliseconds), one value or one per position.
;         Without TILT, each time updates the active state (milliseconds
;         included) and retains the solar wind velocity of the last RECALC.
;         With TILT, the supplied angle is used and EPOCH does not set state.
;     quiet: Suppress the informational messages (rows set to NaN
;         for a nonpositive Pdyn or a negative coupling index; the
;         extrapolation warning above 2).
;     help: Print the calling sequence and return.
;
; Notes:
;     A nonfinite position, tilt or used PARMOD entry,
;     an invalid EPOCH (without TILT) or Pdyn <= 0 gives NaN
;     for that row; the other rows are computed.
;     A negative B-index gives NaN for that row. An index above 2 prints a warning
;     and the model extrapolates, which can give a nonfinite field.
;
; References:
;     Tsyganenko, N. A., and V. A. Andreeva (2015), J. Geophys. Res., 120,
;     8401-8425, doi:10.1002/2015JA021641.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_ta15b.pro $
;-

pro spd_geopack_ta15b,parmod,x,y,z,bx,by,bz,tilt=tilt,epoch=epoch,help=help,quiet=quiet
  compile_opt idl2
  spd_geopack_model,'TA15B',parmod,x,y,z,bx,by,bz,tilt=tilt,epoch=epoch,help=help,quiet=quiet
end
