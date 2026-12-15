;+
; Procedure:
;     spd_geopack_trace_08
;
; Purpose:
;     Trace magnetic field lines in GSW coordinates with the GEOPACK-2008
;     state (spd_geopack_recalc_08). Replacement for GEOPACK_TRACE_08 of the
;     GEOPACK DLM. Arguments and keywords as spd_geopack_trace.
;
; Calling Sequence:
;     spd_geopack_trace_08, xi, yi, zi, dir, par, xf, yf, zf
;
; Keywords:
;     dsmax: Maximum step (Earth radii, default 0.1).
;     err: Permitted step error (default 1e-4).
;     All keywords of spd_geopack_trace.
;
; Notes:
;     Follows TRACE_08 and STEP_08 of GEOPACK-2008.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_trace_08.pro $
;-

pro spd_geopack_trace_08, xi, yi, zi, dir, par, xf, yf, zf, _ref_extra = keywords
  compile_opt idl2
  spd_geopack_trace, xi, yi, zi, dir, par, xf, yf, zf, /spd_v08, _extra = keywords
end
