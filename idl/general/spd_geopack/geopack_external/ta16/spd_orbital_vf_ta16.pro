;+
; Procedure:
;     spd_orbital_vf_ta16
;
; Purpose:
;     Construct vector-field plots from orbital samples of the TA16 model.
;
; Source:
;     external/IDL_GEOPACK/ta16/ta16_test.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/ta16/spd_orbital_vf_ta16.pro $
;-

pro spd_orbital_vf_ta16, name

  get_data, name, data = d

  spd_tta16,name,pdyn=2.0D,yimf=0.0D,symc=-5.0D,xind=1.5D,error=e
  if ~e then return

  get_data, name+'_bta16', data = td
  spd_plot_orbital_vf, d, td
end
