;+
; Procedure:
;     spd_ts07_get_files
;
; Purpose:
;     Download the TS07 tail parameter files and print the downloaded paths.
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
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/ts07/spd_ts07_get_files.pro $
;-

pro spd_ts07_get_files, local_dir=local_dir
  ; Return a list of ts07 parameter filenames

  if ~keyword_set(local_dir) then local_dir=!spedas.geopack_param_dir

  ; 1. Download all files from
  ; http://themis.ssl.berkeley.edu/data/themis/spedas/geopack/tailpar/
  remote_data_dir = "http://themis.ssl.berkeley.edu/data/themis/spedas/geopack/tailpar/"
  relpathnames = "*"
  files = spd_download(remote_file=relpathnames, remote_path=remote_data_dir,local_path = local_dir)

  print, "Files downloaded: ", files

end
