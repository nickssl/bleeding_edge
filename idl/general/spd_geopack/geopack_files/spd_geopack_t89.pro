;+
; Procedure:
;     spd_geopack_t89
;
; Purpose:
;     External magnetic field of the T89c model (Tsyganenko, 1989).
;     Replacement for GEOPACK_T89 of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_t89, iopt, x, y, z, bx, by, bz
;
; Inputs:
;     iopt: Integer activity level 1-7 (Kp = 0,0+ / 1-,1,1+ / 2-,2,2+ / 3-,3,3+ /
;         4-,4,4+ / 5-,5,5+ / >= 6-). Scalar, or one value per position.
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
;     quiet: Accepted for compatibility with the DLM (T89 prints no
;         informational messages).
;     help: Print the calling sequence and return.
;
; Notes:
;     A nonfinite position or tilt, or an invalid EPOCH (without TILT),
;     gives NaN for that row; the other rows are computed.
;
; References:
;     Tsyganenko, N. A. (1989), A magnetospheric magnetic field model with a
;     warped tail current sheet, Planet. Space Sci., 37, 5-20.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_t89.pro $
;-

pro spd_geopack_t89,iopt,x,y,z,bx,by,bz,tilt=tilt,epoch=epoch,help=help,quiet=quiet
  compile_opt idl2
  spd_geopack_model,'T89',iopt,x,y,z,bx,by,bz,tilt=tilt,epoch=epoch,help=help,quiet=quiet
end
