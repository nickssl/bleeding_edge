;+
; Procedure:
;     spd_geopack_help
;
; Purpose:
;     Print the list of spd_geopack procedures. Replacement for GEOPACK_HELP
;     of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_help
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_help.pro $
;-

pro spd_geopack_help
  compile_opt idl2
  print,'SPEDAS native IDL GEOPACK'
  print,'Replace the GEOPACK_ prefix in calls with SPD_GEOPACK_.'
  print,'Initialization: RECALC, RECALC_08, EPOCH'
  print,'Internal fields: IGRF_GEO, IGRF_GSM, DIP'
  print,'  2008: IGRF_GEO_08, IGRF_GSW_08, DIP_08'
  print,'Coordinates: SPHCAR, BSPCAR, BCARSP, CONV_COORD (also _08), GEODGEO_08'
  print,'Tracing: TRACE, TRACE_08'
  print,'Magnetopause: T96_MGNP, SHUETAL_MGNP (also _08)'
  print,'External fields: T89, T96, T01 (/STORM), TS04, TS07, TA15B, TA15N, TA16'
  print,'Coefficients: TS07_SETPATH, TS07_LOADCOEF, TA16_SETPATH'
  print,'Indices: GETB, GETG (/STORM), GETN, GETW, GETSYMHC'
  print,'Units: RE, nT, degrees for TILT, CDF_EPOCH milliseconds for EPOCH.'
  print,'Use /HELP with any procedure for its calling sequence. See spd_geopack.pdf for the manual.'
end
