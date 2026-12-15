;+
; Procedure:
;     spd_ts07_download
;
; Purpose:
;     Download TS07 coefficient files to the local parameter directory.
;
; Keywords:
;     *local_dir*: Output directory. Defaults to !spedas.geopack_param_dir.
;
; Source:
;     external/IDL_GEOPACK/ts07/ts07_download.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/ts07/spd_ts07_download.pro $
;-

pro spd_ts07_download, local_dir=local_dir

  COMPILE_OPT IDL2, hidden

  if spd_ts07_supported() eq 0 then return

  ; Check if local directory exists
  spd_ts07_local_dir_check,local_dir=local_dir

  ; Get a list of parameter filenames
  spd_ts07_get_files, local_dir=local_dir

end
