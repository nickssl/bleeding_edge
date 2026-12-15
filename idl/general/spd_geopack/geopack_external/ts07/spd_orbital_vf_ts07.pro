;+
; Procedure:
;     spd_orbital_vf_ts07
;
; Purpose:
;     Construct vector-field plots from orbital samples of the TS07 model.
;
; Source:
;     external/IDL_GEOPACK/ts07/ts07_test.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/ts07/spd_orbital_vf_ts07.pro $
;-

pro spd_orbital_vf_ts07, name, param_dir, param_file

  get_data, name, data = d

  spd_tts07,name,pdyn=2.0D,error=e,ts07_param_dir=param_dir,ts07_param_file=param_file, $
    skip_ts07_load=(n_elements(param_file) eq 0)
  if ~e then return

  get_data, name+'_bts07', data = td
  spd_plot_orbital_vf, d, td
end
