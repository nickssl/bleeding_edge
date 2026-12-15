;+
; Function:
;     spd_omni2nindex
;
; Purpose:
;     Calculate the Newell coupling index for TA15N from solar-wind
;     inputs on a common five-minute time grid. The instantaneous index is
;
;     N = 0.86 * (V_p/400.0)^(4.0/3.0) * (b_t/5.0)^(2.0/3.0) * abs(sin(theta_c/2.0))^(8.0/3.0)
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
; Notes:
;     See Newell 2007 for details:
;     https://agupubs.onlinelibrary.wiley.com/doi/full/10.1029/2006JA012015
;
;     TA15B and TA15N model description:
;     https://geo.phys.spbu.ru/~tsyganenko/TA15_Model_description.pdf
;
; Source:
;     external/IDL_GEOPACK/ta15/omni2nindex.pro
;
; Examples:
;     n_index = spd_omni2nindex(yimf=yimf, zimf=zimf, V_p=vp)
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/ta15/spd_omni2nindex.pro $
;-

function spd_omni2nindex,yimf=yimf,zimf=zimf, V_p=V_p
  compile_opt idl2

  dims = spd_geopack_dims(yimf, zimf, v_p, count=count)
  spd_geopack_getn, spd_geopack_components(v_p, count), spd_geopack_components(yimf, count), $
    spd_geopack_components(zimf, count), n_index
  return, n_index
end
