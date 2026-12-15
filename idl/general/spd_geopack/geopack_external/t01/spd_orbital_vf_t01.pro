;+
; Procedure:
;     spd_orbital_vf_t01
;
; Purpose:
;     Construct vector-field plots from orbital samples of the T01 model.
;
; Source:
;     external/IDL_GEOPACK/t01/t01_test.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/t01/spd_orbital_vf_t01.pro $
;-

pro spd_orbital_vf_t01, name

  get_data, name, data = d

  spd_tt01,name,pdyn=2.0D,dsti=-30.0D,yimf=0.0D,zimf=-5.0D,g1=6.0D,g2=10.0D,error=e
  if ~e then return

  get_data, name+'_bt01', data = td
  spd_plot_orbital_vf, d, td
end
