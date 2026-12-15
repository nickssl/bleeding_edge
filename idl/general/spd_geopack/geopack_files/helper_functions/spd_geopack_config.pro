;+
; Function:
;     spd_geopack_config
;
; Purpose:
;     Return (or with SET, replace) the coefficient configuration: the TA16
;     coefficient file and its version counter, the TS07 directory and the
;     TS07 load flags. The defaults point to the coef/ directory next to this
;     file; the environment variables GEOPACK_TS07_PATH and GEOPACK_TA16_PATH
;     override them on first use. Relative directories in these variables
;     are resolved against the current directory at that first use.
;
; Calling Sequence:
;     config = spd_geopack_config([set=config])
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_config.pro $
;-

function spd_geopack_config, set = set
  compile_opt idl2
  common spd_geopack_configuration, data
  if n_elements(data) eq 0 then begin
    root = file_dirname(routine_filepath('spd_geopack_config', /is_function))
    data = {ta16:filepath('spd_geo_coef_ta16_rbf.dat', root_dir = filepath('coef', root_dir = root)), $
      ts07:filepath('coef', root_dir = root), ta16version:1L, tailready:0B, dynamicready:0B}
    directory = getenv('GEOPACK_TS07_PATH')
    if directory ne '' then data.ts07 = file_expand_path(directory)
    directory = getenv('GEOPACK_TA16_PATH')
    if directory ne '' then begin
      ; Resolve a relative directory now, as for GEOPACK_TS07_PATH, so that a
      ; later CD does not change which file the first TA16 evaluation reads.
      directory = file_expand_path(directory)
      candidate = filepath('spd_geo_coef_ta16_rbf.dat', root_dir = directory)
      if ~file_test(candidate, /regular) then candidate = filepath('TA16_RBF.par', root_dir = directory)
      data.ta16 = candidate
    endif
  endif
  if n_elements(set) gt 0 then data = set
  return, data
end
