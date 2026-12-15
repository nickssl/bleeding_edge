;+
; Procedure:
;     spd_geopack_t01
;
; Purpose:
;     External magnetic field of the T01 model, or with /STORM of the storm-time T01 model (T01_S).
;     Replacement for GEOPACK_T01 of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_t01, parmod, x, y, z, bx, by, bz
;
; Inputs:
;     parmod: 10-element parameter array, or [n,10] with one row per position.
;         Elements 0-5: Pdyn (nPa), Dst (nT), IMF By (nT), IMF Bz (nT), G1, G2
;         (with /STORM: G2, G3), see spd_geopack_getg.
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
;     storm: Use the storm-time model T01_S.
;     quiet: Do not print the message that T01_S is no longer maintained,
;         nor the count of rows set to NaN for a nonpositive Pdyn.
;     help: Print the calling sequence and return.
;
; Notes:
;     A nonfinite position, tilt or used PARMOD entry,
;     an invalid EPOCH (without TILT) or Pdyn <= 0 gives NaN
;     for that row; the other rows are computed.
;
; References:
;     Tsyganenko, N. A. (2002), J. Geophys. Res., 107(A8), 1179 and 1176.
;     Tsyganenko, N. A., H. J. Singer and J. C. Kasper (2003), J. Geophys.
;     Res., 108(A5), 1209.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_t01.pro $
;-

pro spd_geopack_t01,parmod,x,y,z,bx,by,bz,tilt=tilt,epoch=epoch,help=help,storm=storm,quiet=quiet
  compile_opt idl2
  spd_geopack_model,'T01',parmod,x,y,z,bx,by,bz,tilt=tilt,epoch=epoch,help=help,storm=storm,quiet=quiet
end
