;+
; Procedure:
;     spd_geopack_recalc_08
;
; Purpose:
;     Set the date, time and solar wind velocity for the GEOPACK-2008 family,
;     including the GSW frame. Replacement for GEOPACK_RECALC_08 of the
;     GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_recalc_08, year, doy, hour, minute, second, vgse=vgse, tilt=tilt
;     spd_geopack_recalc_08, year, month, day, hour, minute, second, /date
;
; Inputs:
;     As spd_geopack_recalc, including its calendar ranges, its IGRF-14
;     coefficient limits and solar ephemeris extrapolation outside
;     1901-2099.
;
; Keywords:
;     vgse: Solar wind velocity in GSE (km/s): [vx, vy, vz], or [n,3] for n
;         times. A scalar is VX with VY = +29.78 km/s (Earth's orbital
;         motion), as the DLM message states. Default [-400, 0, 0], for
;         which GSW equals GSM. For a single time, a zero velocity, a
;         nonfinite component, or a wind direction numerically parallel or
;         antiparallel to the magnetic axis raises an error and the state is
;         unchanged. For multiple times each such row gives NaN tilt and
;         does not change the state; the last valid row supplies the saved
;         state, and if all rows are skipped the previous state is kept. A
;         VGSE array of the wrong shape, or an invalid calendar component,
;         raises an error before any row changes the state.
;     date: The second and third arguments are month and day.
;     tilt: Output dipole tilt (degrees) in GSW.
;     quiet: Suppress messages about date limits.
;     help: Print the calling sequence and return.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_recalc_08.pro $
;-

pro spd_geopack_recalc_08, year, a, b, c, d, e, _ref_extra = extra
  compile_opt idl2
  spd_geopack_recalc, year, a, b, c, d, e, /v08, _extra = extra
end
