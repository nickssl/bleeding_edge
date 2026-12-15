;+
; Function:
;     spd_omni2bindex
;
; Purpose:
;     Calculate the Boynton coupling index for TA15B from solar-wind
;     inputs on a common five-minute time grid. The instantaneous index is
;
;     B = (N_p/5.0)^(1/2) * (V_p/400.0)^(5.0/2.0) * (b_t/5.0) * sin(theta_c/2.0)^6
;
;     b_t is the transverse IMF magnitude. The clock angle theta_c is measured
;     from +Z toward +Y in GSM and evaluated in radians. Zero transverse IMF contributes zero.
;
;     The output averages the current and six preceding samples. Include
;     30 minutes of preceding data for a complete first output window.
;     The first six samples are zero. Missing inputs give NaN in each
;     complete window that contains them.
;
; Keywords:
;     *yimf*:  (input) Array giving the IMF Y component in GSM coordinates, e.g, from OMNI_HRO_5min_Y_GSM
;
;     *zimf*:  (input) Array giving the IMF Z component in GSM coordinates, e.g. from OMNI_HRO_5min_Z_GSM
;
;     *v_p*: Solar-wind proton speed in km/s, constant or one value per sample.
;
;     *n_p*:   (input) Solar wind (proton) density, units cm^-3.  e.g. from OMNI_HRO_5min_proton_density
;
; Notes:
;     See Boynton 2011 for details:
;     https://agupubs.onlinelibrary.wiley.com/doi/full/10.1029/2010JA015505
;
;     TA15B and TA15N model description:
;     https://geo.phys.spbu.ru/~tsyganenko/TA15_Model_description.pdf
;
; Source:
;     external/IDL_GEOPACK/ta15/omni2bindex.pro
;
; Examples:
;     b_index = spd_omni2bindex(yimf=yimf, zimf=zimf, N_p=np, V_p=vp)
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/ta15/spd_omni2bindex.pro $
;-

function spd_omni2bindex,yimf=yimf,zimf=zimf, N_p=N_p, V_p=V_p
  compile_opt idl2

  dims = spd_geopack_dims(yimf, zimf, n_p, v_p, count=count)
  spd_geopack_getb, spd_geopack_components(n_p, count), spd_geopack_components(v_p, count), $
    spd_geopack_components(yimf, count), spd_geopack_components(zimf, count), b_index
  return, b_index
end
