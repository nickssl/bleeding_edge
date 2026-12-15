;+
; Function:
;     spd_calc_pdyn
;
; Purpose:
;     Calculate solar-wind dynamic pressure from proton density and speed.
;     Alpha particles are assumed to travel at the proton speed.
;
; Keywords:
;     *n_p*: Proton number density in cm^-3.
;     *v_p*: Proton speed in km/s.
;     *f_alpha*: Alpha-to-proton number density ratio. Defaults to 0.04.
;
; Returns:
;     Dynamic pressure in nPa, including the alpha-particle mass contribution.
;
; References:
;     https://omniweb.gsfc.nasa.gov/ftpbrowser/bow_derivation.html
;
; Source:
;     external/IDL_GEOPACK/calc_pdyn.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/spd_calc_pdyn.pro $
;-

function spd_calc_pdyn,N_p=N_p,V_p=V_p,f_alpha=f_alpha
  COMPILE_OPT idl2

  den = N_p
  spd = V_p

  ; Solar wind dynamic pressure (Pdyn parameter for GEOPACK)
  ; Previous version only accounted for contribution by protons, not alphas, and were not consistent (off by a factor of 1.2) with
  ; OMNI pressure data.
  ;
  ; Derivation of Alpha particle pressure correction is here: https://omniweb.gsfc.nasa.gov/ftpbrowser/bow_derivation.html
  ;
  ; JWL 2021-06-09

  if n_elements(f_alpha) eq 0 then f_alpha=0.04D     ; Ratio of alphas to protons. OMNI assumes 5%; we'll use a sligtly lower default of 4%

  alpha_correction = 1 + 4.0D * f_alpha   ;  4.0 = mass of alpha particle in AMU.  Assumes V_alpha = V_proton.

  pram = alpha_correction * 1.667e-6*den*spd^2 ; 1.667e-6 = proton mass times unit conversions to give result in nPa

  return, pram
end
