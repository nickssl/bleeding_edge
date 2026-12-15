;+
; Function:
;     spd_tsy_valid_param
;
; Purpose:
;     Helper function used by Tsyganenko wrapper routines. Validates model input
;     parameters and interpolates parameters onto position data
;
; Inputs:
;     in_val: tplot variable containing parameter data to be interpolated onto
;         the position data
;     pos_name: the name of the position tplot variable
;
;     Returns -1L on failure
;     SUCCESS is 1 for valid data, including a physical value of -1, and 0 on failure.
;
; Source:
;     external/IDL_GEOPACK/tsy_valid_param.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/spd_tsy_valid_param.pro $
;-

function spd_tsy_valid_param, in_val, pos_name, nearest_neighbor=nearest_neighbor, success=success
  COMPILE_OPT HIDDEN, IDL2
  success = 0
  if undefined(in_val) || undefined(pos_name) then begin
    dprint, dlevel = 0, 'Error in tsy_valid_param, undefined input parameter'
    return, -1l
  endif
  if n_elements(in_val) gt 0 then begin
    ;if in_val is a string, assume in_val is stored in a tplot variable
    if size(in_val, /type) eq 7 then begin
      ; check that in_val is in the list of tplot variables
      if tnames(in_val) eq '' then begin
        message, /continue, in_val + ' is of type string but no tplot variable of that name exists'
        return, -1L
      endif

      tinterpol_mxn, in_val, pos_name, out=d_verify, /ignore_nans, /repeat_extrapolate, nearest_neighbor=nearest_neighbor,  error=e

      if e ne 0 then begin
        success = 1
        return, d_verify.y
      endif else begin
        message, /continue, 'error interpolating ' + in_val + ' onto position data'
        return, -1L
      endelse

    endif else begin
      success = 1
      return, in_val
    endelse
  endif

  message, /continue, 'Warning: Unable to read ' + in_val + ' defaulting to 0.'

  get_data, pos_name, data = d

  return, dblarr(n_elements(d.x))
end
