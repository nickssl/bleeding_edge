;+
; Procedure:
;     spd_orbital_vf_ta15n
;
; Purpose:
;     Construct vector-field plots from orbital samples of the TA15N model.
;
; Source:
;     external/IDL_GEOPACK/ta15/ta15n_test.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/ta15/spd_orbital_vf_ta15n.pro $
;-

pro spd_orbital_vf_ta15n, name

  get_data, name, data = d

  spd_tta15n,name,pdyn=2.0D,yimf=0.0D,zimf=-5.0D,xind=1.5D,error=e
  if ~e then return

  get_data, name+'_bta15n', data = td
  spd_plot_orbital_vf, d, td
end
