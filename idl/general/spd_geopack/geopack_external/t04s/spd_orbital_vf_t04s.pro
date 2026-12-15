;+
; Procedure:
;     spd_orbital_vf_t04s
;
; Purpose:
;     Construct vector-field plots from orbital samples of the T04S model.
;
; Source:
;     external/IDL_GEOPACK/t04s/t04s_test.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/t04s/spd_orbital_vf_t04s.pro $
;-

pro spd_orbital_vf_t04s, name

  get_data, name, data = d

  spd_tt04s,name,pdyn=2.0D,dsti=-30.0D,yimf=0.0D,zimf=-5.0D,w1=8.0D,w2=5.0D,w3=9.5D,w4=30.0D,w5=18.5D,w6=60.0D,error=e
  if ~e then return

  get_data, name+'_bt04s', data = td
  spd_plot_orbital_vf, d, td
end
