;+
; Procedure:
;     spd_ts07_prepare
;
; Purpose:
;     Select the TS07 static coefficients and load the dynamic fit for the observation time.
;
; Notes:
;     Internal native adapter for TS07 static and observation-specific coefficients.
;     A directory containing static tables selects those tables. A directory
;     containing only dynamic fits keeps the active native static configuration,
;     which defaults to the bundled tables.
;     FILE must identify the dynamic fit for the requested observation time.
;     Native calls do not download static files; SPD_TS07_DOWNLOAD is explicit.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/ts07/spd_ts07_prepare.pro $
;-

pro spd_ts07_prepare,dir=dir,file=file
  compile_opt idl2
  config=spd_geopack_config()
  directory=config.ts07
  if n_elements(dir) gt 0 then begin
    if n_elements(dir) ne 1 then message,'TS07_PARAM_DIR must be a scalar directory.'
    directory=dir[0]
  endif
  if n_elements(file) ne 1 then message,'Specify TS07_PARAM_FILE for the observation time, or load coefficients explicitly and set SKIP_TS07_LOAD.'
  requested=file[0]
  filename=requested
  rooted=strmid(requested,0,1) eq path_sep()
  if !version.os_family eq 'Windows' then rooted=rooted || strmid(requested,0,1) eq '/' || strmid(requested,1,1) eq ':'
  if ~rooted && ~file_test(filename,/regular) then begin
    filename=filepath(requested,root_dir=directory)
    if ~file_test(filename,/regular) && n_elements(dir) eq 0 then begin
      defsysv,'!spedas',exists=has_spedas
      if has_spedas then begin
        if !spedas.geopack_param_dir ne '' then filename=filepath(requested,root_dir=!spedas.geopack_param_dir)
      endif
    endif
  endif
  if ~file_test(filename,/regular) then message,'Cannot find TS07 dynamic coefficient file: '+filename
  if n_elements(dir) gt 0 then begin
    merged=filepath('spd_geo_coef_ts07_tail.dat',root_dir=directory)
    original=filepath('tailamebhr1.par',root_dir=directory)
    subdir=filepath('TAIL_PAR',root_dir=directory)
    if file_test(merged,/regular) || file_test(original,/regular) || file_test(subdir,/directory) then $
      spd_geopack_ts07_setpath,directory,/quiet
  endif
  spd_geopack_ts07_loadcoef,filename,/quiet
end
