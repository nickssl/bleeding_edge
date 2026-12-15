;+
; Procedure:
;     spd_get_tsy_params
;
; Purpose:
;     Prepare the external-field driver array on a five-minute grid and store it
;     as a tplot variable for the selected magnetic field model.
;
; Inputs:
;     dst_tvar: Tplot Dst index [nT] for T96, T01 and T04S.
;     imf_tvar: Tplot IMF vector in GSM coordinates [nT], or a pair of
;               component variables when /imf_yz is set.
;     np_tvar: Tplot solar-wind proton number density [cm^-3].
;     vp_tvar: Tplot solar-wind proton velocity or speed [km/s].
;     model: T96, T01, T04S, TS07, TA15B, TA15N or TA16, case-insensitive.
;
; Keywords:
;     *newname*: Output tplot variable name. The default uses the model
;                name followed by '_par'.
;     *trange*: Start and end times in Unix seconds. Defaults to the
;               current SPEDAS time range.
;     *speed*: Use scalar speeds in vp_tvar. Otherwise take the vector magnitude.
;     *imf_yz*: Use a composite imf_tvar with the By and Bz tplot names,
;               in that order.
;     *g_coefficients*: Tplot variable containing G1 and G2 for T01.
;     *w_coefficients*: Tplot variable containing W1 through W6 for T04S.
;     *xind*: Tplot coupling index. TA15B uses the Boynton B index;
;             TA15N and TA16 use the Newell N index.
;     *pressure_tvar*: Tplot dynamic pressure [nPa]. The parameter builders can
;                      also calculate pressure from proton density and speed.
;     *symh_tvar*: TA16 raw SYM-H tplot variable [nT].
;     *symc_tvar*: TA16 pressure-corrected SYM-H tplot variable [nT],
;                  used in preference to raw SYM-H.
;
; Examples:
;     store_data, 'omni_imf', data=['OMNI_HRO_1min_BY_GSM', 'OMNI_HRO_1min_BZ_GSM']
;     spd_get_tsy_params, dst, 'omni_imf', density, velocity, 't96', /imf_yz
;
; Source:
;     external/IDL_GEOPACK/get_tsy_params.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/spd_get_tsy_params.pro $
;-

pro spd_get_tsy_params,dst_tvar,imf_tvar,Np_tvar,Vp_tvar,model,newname=newname,$
  trange=trange,speed=speed,imf_yz=imf_yz,g_coefficients=g_coefficients,$
  w_coefficients=w_coefficients,xind=xind,pressure_tvar=pressure_tvar, $
  symh_tvar=symh_tvar, symc_tvar=symc_tvar

  COMPILE_OPT idl2

  if strlowcase(model) eq 'ts07' then begin
    spd_get_ts07_params,Np_tvar=Np_tvar,Vp_tvar=Vp_tvar,pressure_tvar=pressure_tvar,newname=newname,trange=trange,speed=speed
    return
  endif else if (strlowcase(model) eq 'ta15b') || (strlowcase(model) eq 'ta15n') then begin
    spd_get_ta15_params,imf_tvar=imf_tvar,Np_tvar=Np_tvar,Vp_tvar=Vp_tvar, $
      imf_yz=imf_yz,newname=newname,trange=trange,speed=speed,model=model, $
      xind_tvar=xind,pressure_tvar=pressure_tvar
    return
  endif else if (strlowcase(model) eq 'ta16') then begin
    spd_get_ta16_params, imf_tvar=imf_tvar, np_tvar=np_tvar, vp_tvar=vp_tvar, $
      imf_yz=imf_yz, speed=speed, pressure_tvar=pressure_tvar, xind_tvar=xind, $
      symh_tvar=symh_tvar, symc_tvar=symc_tvar, trange=trange, newname=newname
    return
  endif

  if not keyword_set(trange) then tlims = timerange(/current) else tlims=trange

  ;identify the number of 5 minute time intervals in the specified range
  n = fix(tlims[1]-tlims[0],type=3)/300 +1
  ;the geopack parameter generating functions only work on 5 minute intervals

  ;construct a time array
  ntimes=dindgen(n)*300+tlims[0]

  if size(dst_tvar,/type) ne 7 then message,'dst_tvar must be a string'

  if tnames(dst_tvar) eq '' then message,'dst_tvar must be a valid tplot variable'

  ; deflag Dst data
  tdeflag, dst_tvar, 'linear', /overwrite
  get_data,dst_tvar,data=d

  dst_times = d.x
  dst_val = d.y


  if size(imf_tvar,/type) ne 7 then message,'imf_tvar must be a string'

  if tnames(imf_tvar) eq '' then message,'imf_tvar must be a valid tplot variable'

  if keyword_set(imf_yz) then begin

    get_data,imf_tvar,data=d

    if n_elements(d) ne 2 then message,'Wrong format for imf_yz tvar'

    if tnames(d[0]) eq '' then message,'imf_tvar y component is invalid tplot variable'

    if tnames(d[1]) eq '' then message,'imf_tvar z component is invalid tplot variable'

    ; deflag Y component of the IMF
    tdeflag, d[0], 'linear', /overwrite
    get_data,d[0],data=dy

    imf_y_times = dy.x
    imf_y = dy.y

    ; deflag Z component of the IMF
    tdeflag, d[1], 'linear', /overwrite
    get_data,d[1],data=dz

    imf_z_times = dz.x
    imf_z = dz.y

  endif else begin
    ; deflag the IMF
    tdeflag, imf_tvar, 'linear', /overwrite
    get_data,imf_tvar,data=d

    imf_y_times = d.x
    imf_z_times = d.x
    imf_vec = d.y
    imf_y = imf_vec[*,1]
    imf_z = imf_vec[*,2]


  endelse

  if size(Np_tvar,/type) ne 7 then message,'Np_tvar must be a string'

  if tnames(Np_tvar) eq '' then message,'Np_tvar must be a valid tplot variable'

  ; deflag solar wind density
  tdeflag, Np_tvar, 'linear', /overwrite

  get_data,Np_tvar,data=d

  wind_den_times = d.x
  wind_den = d.y

  if size(Vp_tvar,/type) ne 7 then message,'Vp_tvar must be a string'

  if tnames(Vp_tvar) eq '' then message,'Vp_tvar must be a valid tplot variable'

  ; deflag solar wind velocity
  tdeflag, Vp_tvar, 'linear', /overwrite
  get_data,Vp_tvar,data=d

  wind_spd_times = d.x

  if ~keyword_set(speed) then begin
    wind_spd = sqrt(total(d.y^2,2))
  endif else begin
    wind_spd = d.y
  endelse

  dst = interpol(dst_val,dst_times,ntimes)
  imf_y = interpol(imf_y,imf_y_times,ntimes)
  imf_z = interpol(imf_z,imf_z_times,ntimes)
  den = interpol(wind_den,wind_den_times,ntimes)
  spd = interpol(wind_spd,wind_spd_times,ntimes)

  ; Solar wind dynamic pressure (Pdyn parameter for GEOPACK)
  ; Previous version only accounted for contribution by protons, not alphas, and were not consistent (off by a factor of 1.2) with
  ; OMNI pressure data.

  if (size(pressure_tvar,/type) eq 7) && (tnames(pressure_tvar) ne '') then begin

    ; deflag solar wind pressure
    tdeflag, pressure_tvar, 'linear', /overwrite

    get_data,pressure_tvar,data=d

    pram_times = d.x
    pram_vals = d.y
    pram = interpol(pram_vals,pram_times,ntimes)

  endif else begin
    ; Calculate solar wind dynamic pressure from proton speed and density, assuming the default fraction of alpha particles (f_alpha = 0.04)
    ; JWL 2021-060-18

    dprint,'No pressure variable supplied, calculating from proton speed and density'
    pram = spd_calc_pdyn(V_p=spd,N_p=den)

    ; No need to interploate to ntimes, since spd and den are already interpolated
  endelse

  if strlowcase(model) eq 't01' then begin
    if ~keyword_set(g_coefficients) then begin
      ; the user didn't specify a tplot variable containing G coefficients,
      ; need to calculate them using Geopack
      spd_geopack_getg,spd,imf_y,imf_z,out

    endif else begin
      if tnames(g_coefficients) ne '' then begin
        tdeflag, g_coefficients, 'linear', /overwrite
        get_data, g_coefficients, data=g_coeff_data
        if is_struct(g_coeff_data) then begin
          g1 = interpol(g_coeff_data.Y[*,0], g_coeff_data.X, ntimes)
          g2 = interpol(g_coeff_data.Y[*,1], g_coeff_data.X, ntimes)
          out = [[g1],[g2]]
        endif else begin
          ; invalid/no data in the tplot variable
          dprint, dlevel = 1, 'Error reading the tplot variable containing the G coefficients - invalid structure returned'
          return
        endelse
      endif else begin
        ; the user set the w_coefficients keyword, but not
        ; with a valid tplot variable
        dprint, dlevel = 1, 'Error reading G coefficients tplot variable - not found in tplot_names'
        return
      endelse
    endelse
    par = {x:ntimes,y:[[pram],[dst],[imf_y],[imf_z],[out[*,0]],[out[*,1]],[dblarr(n)],[dblarr(n)],[dblarr(n)],[dblarr(n)]]}

    if not keyword_set(newname) then newname = 't01_par'

  endif else if (strlowcase(model) eq 't04s') then begin

    if ~keyword_set(w_coefficients) then begin
      ; the user didn't specify a tplot variable containing W coefficients,
      ; need to calculate them using Geopack
      spd_geopack_getw,den,spd,imf_z,out
    endif else begin
      if tnames(w_coefficients) ne '' then begin
        tdeflag, w_coefficients, 'linear', /overwrite
        get_data, w_coefficients, data=w_coeff_data
        if is_struct(w_coeff_data) then begin
          w1 = interpol(w_coeff_data.Y[*,0], w_coeff_data.X, ntimes)
          w2 = interpol(w_coeff_data.Y[*,1], w_coeff_data.X, ntimes)
          w3 = interpol(w_coeff_data.Y[*,2], w_coeff_data.X, ntimes)
          w4 = interpol(w_coeff_data.Y[*,3], w_coeff_data.X, ntimes)
          w5 = interpol(w_coeff_data.Y[*,4], w_coeff_data.X, ntimes)
          w6 = interpol(w_coeff_data.Y[*,5], w_coeff_data.X, ntimes)
          out = [[w1],[w2],[w3],[w4],[w5],[w6]]
        endif else begin
          ; invalid/no data in the tplot variable
          dprint, dlevel = 1, 'Error reading the tplot variable containing the W coefficients - invalid structure returned'
          return
        endelse
      endif else begin
        ; the user set the w_coefficients keyword, but not
        ; with a valid tplot variable
        dprint, dlevel = 1, 'Error reading W coefficients tplot variable - not found in tplot_names'
        return
      endelse
    endelse
    par = {x:ntimes,y:[[pram],[dst],[imf_y],[imf_z],[out[*,0]],[out[*,1]],[out[*,2]],[out[*,3]],[out[*,4]],[out[*,5]]]}
    if not keyword_set(newname) then begin
      if (strlowcase(model) eq 'ts07') then newname = 'ts07_par' else newname = 't04s_par'
    endif
  endif else if strlowcase(model) eq 't96' then begin

    par = {x:ntimes,y:[[pram],[dst],[imf_y],[imf_z],[dblarr(n)],[dblarr(n)],[dblarr(n)],[dblarr(n)],[dblarr(n)],[dblarr(n)]]}

    if not keyword_set(newname) then newname = 't96_par'

  endif else message,'model name unrecognized'

  store_data,newname,data=par

end
