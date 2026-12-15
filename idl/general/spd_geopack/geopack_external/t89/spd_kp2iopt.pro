;+
; Function:
;     spd_kp2iopt
;
; Purpose:
;     Convert Kp to the T89 magnetic activity parameter IOPT.
;
; Inputs:
;     kp: Scalar or array of Kp values, or the name of a tplot Kp variable.
;         Fractional values preserve the distinction between Kp 2+, 3-, etc.
;
; Keywords:
;     *varname*: Position tplot variable whose sample times are used for
;                nearest-neighbor interpolation when kp is a variable name.
;     *plus1*: Preserve the fractional part of Kp + 1. The default rounds
;              Kp + 1 to the nearest integer.
;
; Returns:
;     Double-precision IOPT values limited to the interval [1, 7].
;
; Source:
;     external/IDL_GEOPACK/t89/kp2iopt.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/t89/spd_kp2iopt.pro $
;-

function spd_kp2iopt, kp,varname=varname, plus1=plus1

  ;if kp is a string, assume kp is stored in a tplot variable
  if size(kp,/type) eq 7 then begin
    if tnames(kp) eq '' then begin
      message,'kp is of type string but no tplot variable exists with name='+kp
    endif

    ;make sure there are an appropriate number of kp values in the array
    tinterpol_mxn,kp,varname,out=d_kp,/nearest_neighbor,/ignore_nans,error=e

    if e ne 0 then begin
      kp_dat = d_kp.y
    endif else begin
      message,'error interpolating kp onto position data '+varname
    endelse

  endif else kp_dat = kp  ; if not a tplot variable

  ; Now convert kp_dat to iopt values
  if keyword_set(plus1) then iopt=kp_dat+1.0D else iopt=double(floor(kp_dat+1.5D))
  ; Force to valid iopt range
  iopt=iopt > 1.0D
  iopt=iopt < 7.0D
  return, iopt
end
