;+
; Procedure:
;     spd_geopack_ta16_setpath
;
; Purpose:
;     Select the TA16 coefficient file. Replacement for GEOPACK_TA16_SETPATH
;     of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_ta16_setpath, path
;
; Inputs:
;     path: A coefficient file, or a directory containing
;         spd_geo_coef_ta16_rbf.dat or Tsyganenko's TA16_RBF.par. The file in
;         coef/ is used by default. The environment variable GEOPACK_TA16_PATH
;         is also honored; a relative directory in it is resolved when the
;         configuration is first read. A relative PATH is resolved when
;         selected. Each call reloads the coefficients. If the file
;         cannot supply the required finite values, the active fit is kept.
;
; Keywords:
;     quiet: Do not print the selected file.
;     help: Print the calling sequence and return.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_ta16_setpath.pro $
;-

pro spd_geopack_ta16_setpath, path, quiet=quiet, help=help
  compile_opt idl2
  if keyword_set(help) then begin
    print, 'spd_geopack_ta16_setpath, path, /QUIET'
    return
  endif
  if n_elements(path) ne 1 then message, 'PATH must be a scalar directory or filename.'

  filename = path
  if file_test(path,/directory) then begin
    filename = filepath('spd_geo_coef_ta16_rbf.dat', root_dir=path)
    if ~file_test(filename,/regular) then filename = filepath('TA16_RBF.par', root_dir=path)
  endif
  if ~file_test(filename,/regular) then message, 'Cannot find TA16 coefficient file: '+filename

  ; Advance the fit version even when reloading the same filename. Users can
  ; replace the file in place and use SETPATH to invalidate the active weights.
  config = spd_geopack_config()
  config.ta16version += 1L
  spd_geopack_ta16_loadcoef, filename, config.ta16version
  ; Store an absolute name: TA16 rereads this file after a version change.
  config.ta16 = file_expand_path(filename)
  unused = spd_geopack_config(set=config)
  if ~keyword_set(quiet) then print, 'TA16 coefficients: ', filename
end
