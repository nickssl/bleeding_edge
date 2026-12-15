;+
; Procedure:
;     spd_geopack_t96
;
; Purpose:
;     External magnetic field of the T96 model (T96_01).
;     Replacement for GEOPACK_T96 of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_t96, parmod, x, y, z, bx, by, bz
;
; Inputs:
;     parmod: 10-element parameter array, or [n,10] with one row per position.
;         Elements 0-3: Pdyn (nPa), Dst (nT), IMF By (nT), IMF Bz (nT).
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
;     A missing coordinate, tilt, epoch or driver, or Pdyn <= 0, gives NaN
;     for that sample.
;     A nonfinite, fill (-1d31) or out-of-range EPOCH gives NaN even with TILT.
;
; References:
;     Tsyganenko, N. A. (1995), J. Geophys. Res., 100, 5599.
;     Tsyganenko, N. A., and D. P. Stern (1996), J. Geophys. Res., 101, 27187.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_t96.pro $
;-

pro spd_geopack_t96,parmod,x,y,z,bx,by,bz,tilt=tilt,epoch=epoch,help=help,quiet=quiet
  compile_opt idl2
  spd_geopack_model,'T96',parmod,x,y,z,bx,by,bz,tilt=tilt,epoch=epoch,help=help,quiet=quiet
end
