;+
; Procedure:
;     spd_geopack_ta16
;
; Purpose:
;     External magnetic field of the TA16 RBF model (corrected version of 23 November 2021).
;     Replacement for GEOPACK_TA16 of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_ta16, parmod, x, y, z, bx, by, bz
;
; Inputs:
;     parmod: 10-element parameter array, or [n,10] with one row per position.
;         Elements 0-3: Pdyn (nPa), SymHc (nT, see spd_geopack_getsymhc),
;         N-index averaged over the 30 minutes before (spd_geopack_getn) and
;         IMF By averaged over the 30 minutes before (nT).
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
;         for a nonpositive Pdyn).
;     help: Print the calling sequence and return.
;
; Notes:
;     A nonfinite position, tilt or used PARMOD entry,
;     an invalid EPOCH (without TILT) or Pdyn <= 0 gives NaN
;     for that row; the other rows are computed.
;     The fitted coefficients are read from coef/spd_geo_coef_ta16_rbf.dat
;     unless spd_geopack_ta16_setpath selects another file. The model is valid
;     sunward of X = -15 RE.
;
; References:
;     Tsyganenko, N. A., and V. A. Andreeva (2016), J. Geophys. Res., 121,
;     doi:10.1002/2016JA023217.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_ta16.pro $
;-

pro spd_geopack_ta16,parmod,x,y,z,bx,by,bz,tilt=tilt,epoch=epoch,help=help,quiet=quiet
  compile_opt idl2
  spd_geopack_model,'TA16',parmod,x,y,z,bx,by,bz,tilt=tilt,epoch=epoch,help=help,quiet=quiet
end
