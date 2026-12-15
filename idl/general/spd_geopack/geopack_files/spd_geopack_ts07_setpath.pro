;+
; Procedure:
;     spd_geopack_ts07_setpath
;
; Purpose:
;     Select the directory of the static TS07D tail coefficients.
;     Replacement for GEOPACK_TS07_SETPATH of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_ts07_setpath, path
;
; Inputs:
;     path: Directory containing spd_geo_coef_ts07_tail.dat, or the 45 files
;         of TAIL_PAR.zip (directly or in a TAIL_PAR subdirectory). The coef/
;         directory is used by default; the environment variable
;         GEOPACK_TS07_PATH is also honored. A relative directory is resolved
;         when selected. A failed read or invalid coefficient leaves the
;         previously loaded tables and path active.
;
; Keywords:
;     quiet: Do not print the selected directory.
;     help: Print the calling sequence and return.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_ts07_setpath.pro $
;-

pro spd_geopack_ts07_setpath, path, quiet=quiet, help=help
  compile_opt idl2
  if keyword_set(help) then begin
    print, 'spd_geopack_ts07_setpath, path, /QUIET'
    return
  endif
  if n_elements(path) ne 1 then message, 'PATH must be a scalar directory.'
  if ~file_test(path,/directory) then message, 'TS07 directory does not exist: '+path
  spd_geopack_ts07_tailcoef, directory=path
  if ~keyword_set(quiet) then print, 'TS07 static coefficients: ', path
end
