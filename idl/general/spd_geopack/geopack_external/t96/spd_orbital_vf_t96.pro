;+
; Procedure:
;     spd_orbital_vf_t96
;
; Purpose:
;     Construct vector-field plots from orbital samples of the T96 model.
;
; Source:
;     external/IDL_GEOPACK/t96/t96_test.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/t96/spd_orbital_vf_t96.pro $
;-

pro spd_orbital_vf_t96, name

  get_data, name, data = d

  spd_tt96,name,pdyn=2.0D,dsti=-30.0D,yimf=0.0D,zimf=-5.0D,error=e
  if ~e then return

  get_data, name+'_bt96', data = td
  spd_plot_orbital_vf, d, td
end
