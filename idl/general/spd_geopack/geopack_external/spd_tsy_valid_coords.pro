;+
; Function:
;     spd_tsy_valid_coords
;
; Purpose:
;     Helper function used by Tsyganenko wrapper routines - checks coordinate system in dlimits structure
;
; Inputs:
;     dlimits: dlimits structure from the tplot position variable
;
; Outputs:
;     Returns -1 on failure, +1 on success
;
; Keywords:
;     *geopack_2008*: specify to use the 2008 version of Geopack library.
;
; Source:
;     external/IDL_GEOPACK/tsy_valid_coords.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/spd_tsy_valid_coords.pro $
;-

function spd_tsy_valid_coords, dlimits, geopack_2008 = geopack_2008
  if ~is_struct(dlimits) then begin
    message, /continue, 'dlimits structure not set, make sure input variables are in gsm coordinates or results will be invalid'
    return, -1
  endif else begin
    str_element, dlimits, 'data_att', success = s
    if s eq 0 then begin
      message, /continue, 'dlimits.data_att structure not set, make sure input variables are in gsm coordinates or results will be invalid'
      return, -1
    endif else begin
      str_element, dlimits.data_att, 'coord_sys', success = s
      if s eq 0 then begin
        message, /continue, 'dlimits.data_att.coord_sys value not set, make sure input variables are in gsm coordinates or results will be invalid'
        return, -1
      endif else if strlowcase(dlimits.data_att.coord_sys) ne 'gsm' then begin
        message, /continue, 'input variable is in the wrong coordinate system, returning'
        return, -1 ;definitely wrong coordinate system=error
      endif
    endelse
  endelse
  return, 1
end
