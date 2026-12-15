;+
; Procedure:
;     spd_geopack_ts07
;
; Purpose:
;     External magnetic field of the TS07D model for the fit loaded with spd_geopack_ts07_loadcoef.
;     Replacement for GEOPACK_TS07 of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_ts07, parmod, x, y, z, bx, by, bz
;
; Inputs:
;     parmod: 10-element parameter array, or [n,10] with one row per position.
;         Element 0: Pdyn (nPa); the other elements are not used.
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
;     iopgen: 0 all sources (default), 1 dipole shielding, 2 equatorial
;         (tail and ring current) expansion, 3 field-aligned currents. 4 is
;         accepted and gives zero (TS07D has no separate ring current module).
;     quiet: Suppress the informational messages (rows set to NaN
;         for a nonpositive Pdyn).
;     help: Print the calling sequence and return.
;
; Notes:
;     A nonfinite position, tilt or used PARMOD entry,
;     an invalid EPOCH (without TILT) or Pdyn <= 0 gives NaN
;     for that row; the other rows are computed.
;     Load a time-specific dynamic fit with spd_geopack_ts07_loadcoef first.
;     The static tail tables come from coef/ or spd_geopack_ts07_setpath.
;
; References:
;     Tsyganenko, N. A., and M. I. Sitnov (2007), J. Geophys. Res., 112,
;     A06225, doi:10.1029/2007JA012260.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_ts07.pro $
;-

pro spd_geopack_ts07,parmod,x,y,z,bx,by,bz,tilt=tilt,epoch=epoch,help=help,quiet=quiet,iopgen=iopgen
  compile_opt idl2
  spd_geopack_model,'TS07',parmod,x,y,z,bx,by,bz,tilt=tilt,epoch=epoch,help=help,quiet=quiet,iopgen=iopgen
end
