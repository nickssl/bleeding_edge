;+
; Procedure:
;     spd_ts07_local_dir_create
;
; Purpose:
;     Create the local directory used for TS07 coefficients.
;
; Source:
;     external/IDL_GEOPACK/ts07/ts07_local_dir_check.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/ts07/spd_ts07_local_dir_create.pro $
;-

pro spd_ts07_local_dir_create, dir=dir
  ; Create local directory for parameter files
  if ~keyword_set(dir) then begin
    cdfdir = !spedas.temp_cdf_dir
    if cdfdir eq '' then begin
      spedas_init, reset=1
      dir = !spedas.temp_cdf_dir
    endif else begin
      dir = spd_string_replacen(cdfdir, 'cdaweb', 'geopack_par')
      if strmid(dir, 0,1, /reverse_offset) ne path_sep() then dir += path_sep()
      if ~STRMATCH(dir, '*geopack_par*' , /FOLD_CASE ) then dir = dir + 'geopack_par' + path_sep()
    endelse
  endif
  FILE_MKDIR, dir
  !spedas.geopack_param_dir = dir
  spedas_write_config
end
