;+
; Procedure:
;     spd_tcalc_pdyn
;
; Purpose:
;     Calculate solar-wind dynamic pressure from tplot density and velocity
;     measurements and store it in a tplot variable.
;
; Keywords:
;     *n_p_tvar*: Tplot variable containing proton number density in cm^-3.
;     *v_p_tvar*: Tplot variable containing proton velocity in km/s.
;     *speed*: Treat the velocity data as scalar speeds.
;     *f_alpha*: Alpha-to-proton number density ratio. Defaults to 0.04.
;     *times*: Output sample times. Defaults to the density timestamps.
;     *newname*: Output tplot variable name. Defaults to 'Pdyn'.
;
; Notes:
;     TDEFLAG interpolates flagged density and velocity samples in place.
;     The output timeseries is in nPa.
;
; References:
;     https://omniweb.gsfc.nasa.gov/ftpbrowser/bow_derivation.html
;
; Source:
;     external/IDL_GEOPACK/tcalc_pdyn.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/spd_tcalc_pdyn.pro $
;-

pro spd_tcalc_pdyn,N_p_tvar=N_p_tvar,V_p_tvar=V_p_tvar,f_alpha=f_alpha,newname=newname,times=times,speed=speed

  COMPILE_OPT idl2

  if size(N_p_tvar,/type) ne 7 then message,'N_p_tvar must be a string'
  if tnames(N_p_tvar) eq '' then message,N_p_tvar + ' not a valid tplot variable'

  ; deflag solar wind density
  tdeflag, N_p_tvar, 'linear', /overwrite
  get_data,N_p_tvar,data=d
  wind_den_times = d.x
  wind_den = d.y

  if size(V_p_tvar,/type) ne 7 then message,'V_p_tvar must be a string'
  if tnames(V_p_tvar) eq '' then message,V_p_tvar+' not a valid tplot variable'

  ; deflag solar wind velocity
  tdeflag, V_p_tvar, 'linear', /overwrite
  get_data,V_p_tvar,data=d

  wind_spd_times = d.x

  if ~keyword_set(speed) then begin
    wind_spd = sqrt(total(d.y^2,2))
  endif else begin
    wind_spd = d.y
  endelse

  if n_elements(times) eq 0 then times=wind_den_times

  ; The tdeflag calls above will have removed NaNs from the input variables by this point.  If that changes (e.g. to avoid modifying the inputs),
  ; the interpolation should probably be changed to use tinterpolate_mxn, /ignore_nans to avoid propagating NaNs into the modeling routines.

  den = interpol(wind_den,wind_den_times,times)
  spd = interpol(wind_spd,wind_spd_times,times)

  ; Calculate the dynamic pressure from the proton density, proton speed, and fraction of alpha particles

  pram = spd_calc_pdyn(N_p=den, V_p=spd, f_alpha=f_alpha)

  if n_elements(newname) eq 0 then newname='Pdyn'

  store_data,newname,data={x:times,y:pram}
  options,newname,ysubtitle='[nPa]'


end
