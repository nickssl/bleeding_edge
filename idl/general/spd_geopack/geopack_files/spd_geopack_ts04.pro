;+
; Procedure:
;     spd_geopack_ts04
;
; Purpose:
;     External magnetic field of the TS04 (TS05) storm-time model.
;     Replacement for GEOPACK_TS04 of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_ts04, parmod, x, y, z, bx, by, bz
;
; Inputs:
;     parmod: 10-element parameter array, or [n,10] with one row per position.
;         Elements 0-9: Pdyn (nPa), Dst (nT), IMF By (nT), IMF Bz (nT), W1-W6
;         (see spd_geopack_getw).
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
;     iopgen: 0 all sources (default), 1 dipole shielding, 2 tail, 3
;         Birkeland currents, 4 ring current, 5 IMF interconnection.
;     iopt: Tail modes: 0 both (default), 1 or 2.
;     iopb: Birkeland currents: 0 both regions (default), 1 or 2.
;     iopr: Ring current: 0 both (default), 1 symmetric, 2 partial.
;     quiet: Suppress the informational messages (rows set to NaN
;         for a nonpositive Pdyn).
;     help: Print the calling sequence and return.
;
; Notes:
;     A nonfinite position, tilt or used PARMOD entry,
;     an invalid EPOCH (without TILT) or Pdyn <= 0 gives NaN
;     for that row; the other rows are computed.
;     Each selected contribution depends only on the current inputs (the
;     DLM partial fields can depend on the previous call).
;
; References:
;     Tsyganenko, N. A., and M. I. Sitnov (2005), J. Geophys. Res., 110,
;     A03208, doi:10.1029/2004JA010798.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_ts04.pro $
;-

pro spd_geopack_ts04, parmod, x, y, z, bx, by, bz, tilt=tilt, epoch=epoch, help=help, quiet=quiet, $
  iopgen=iopgen, iopt=iopt, iopb=iopb, iopr=iopr
  compile_opt idl2
  spd_geopack_model, 'TS04', parmod, x, y, z, bx, by, bz, tilt=tilt, epoch=epoch, help=help, quiet=quiet, $
    iopgen=iopgen, iopt=iopt, iopb=iopb, iopr=iopr
end
