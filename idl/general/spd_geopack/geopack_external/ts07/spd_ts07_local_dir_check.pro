;+
; Procedure:
;     spd_ts07_local_dir_check
;
; Purpose:
;     Check to see if SPEDAS configuration directory for downloaded TS07 coefficient files needs to be created
;
;     http://themis.ssl.berkeley.edu/data/themis/spedas/geopack/tailpar/
;     http://themis.ssl.berkeley.edu/data/themis/spedas/geopack/spdf/
;
; Source:
;     external/IDL_GEOPACK/ts07/ts07_local_dir_check.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/ts07/spd_ts07_local_dir_check.pro $
;-

pro spd_ts07_local_dir_check,local_dir=local_dir
  ; Check if local geopack parameters dir is defined
  ; if it is not, then define it
  spedas_init

  if ~keyword_set(local_dir) then local_dir=!spedas.geopack_param_dir
  if local_dir eq '' then spd_ts07_local_dir_create,dir=local_dir
  if ~file_test(local_dir,/directory) then file_mkdir,local_dir

end
