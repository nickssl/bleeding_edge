;+
; Procedure:
;     spd_orbital_vf_t89
;
; Purpose:
;     Construct vector-field plots from orbital samples of the T89 model.
;
; Source:
;     external/IDL_GEOPACK/t89/t89_test.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/t89/spd_orbital_vf_t89.pro $
;-

pro spd_orbital_vf_t89, name

  get_data, name, data = d

  spd_tt89, name,kp=2.0D,error=e
  if ~e then return

  get_data, name+'_bt89', data = td
  spd_plot_orbital_vf, d, td
end
