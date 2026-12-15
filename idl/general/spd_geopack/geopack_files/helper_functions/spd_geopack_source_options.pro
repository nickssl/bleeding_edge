;+
; Function:
;     spd_geopack_source_options
;
; Purpose:
;     Check the TS04 (IOPGEN, IOPT, IOPB, IOPR) or TS07 (IOPGEN) source
;     selectors and return them as a 4-element LONG array.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_source_options.pro $
;-

; Return one source selector after checking its value before integer conversion.
function spd_geopack_source_option, value, name, maximum
  compile_opt idl2
  if n_elements(value) eq 0 then return, 0L
  error = name + ' must be one integer in 0..' + strtrim(maximum, 2) + '.'
  if n_elements(value) ne 1 then message, error
  number = value[0]
  if size(number, /type) eq 7 then begin
    ; IDL numeric conversion alone can silently accept a prefix or give zero.
    token = strtrim(number, 2)
    if ~stregex(token, '^[+-]?([0-9]+\.?[0-9]*|\.[0-9]+)([EeDd][+-]?[0-9]+)?$', /boolean) then message, error
    number = double(token)
  endif
  if ~finite(number) then message, error
  selected = where(number eq dindgen(maximum + 1L), count)
  if count eq 0 then message, error
  return, selected[0]
end

; The same source selections apply to a direct field and to every trace step.
function spd_geopack_source_options, model, iopgen, iopt, iopb, iopr
  compile_opt idl2
  options = lonarr(4)
  if model eq 'TS04' then begin
    options[0] = spd_geopack_source_option(iopgen, 'TS04 IOPGEN', 5)
    options[1] = spd_geopack_source_option(iopt, 'TS04 IOPT', 2)
    options[2] = spd_geopack_source_option(iopb, 'TS04 IOPB', 2)
    options[3] = spd_geopack_source_option(iopr, 'TS04 IOPR', 2)
  endif else if model eq 'TS07' then $
    options[0] = spd_geopack_source_option(iopgen, 'TS07 IOPGEN', 4)
  return, options
end
