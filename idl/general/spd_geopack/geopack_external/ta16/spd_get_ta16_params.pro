;+
; Procedure:
;     spd_get_ta16_params
;
; Purpose:
;     Interpolate solar-wind and geomagnetic inputs to five-minute intervals
;     and store the ten-component TA16 parameter array as a tplot variable.
;
; Keywords:
;     *imf_tvar*: GSM IMF vector tplot variable [nT].
;     *imf_yz*: Use a composite IMF tplot variable containing separate
;               names for By and Bz, in that order.
;     *pressure_tvar*: Tplot dynamic pressure [nPa]. If omitted, calculate
;                      pressure from proton density and speed.
;     *np_tvar*: Proton density tplot variable [cm^-3] for calculating pressure.
;     *vp_tvar*: Proton velocity tplot variable [km/s] for calculating pressure
;                or the Newell index.
;     *speed*: Use scalar speeds in vp_tvar. Otherwise take the vector magnitude.
;     *xind_tvar*: Tplot Newell N index. If omitted, calculate the index
;                  from solar-wind speed and IMF By and Bz.
;     *symc_tvar*: Tplot pressure-corrected SYM-H [nT]. Supply this or symh_tvar.
;     *symh_tvar*: Tplot raw SYM-H [nT]. When symc_tvar is absent,
;                  spd_symh2symc computes the corrected index using pressure.
;     *trange*: Start and end times in Unix seconds. Defaults to the current
;               SPEDAS time range. The first output sample is at the start time.
;     *newname*: Output tplot variable name (default 'ta16_par').
;
; Outputs:
;     The first four columns contain dynamic pressure [nPa], corrected SYM-H
;     [nT], Newell index and GSM By [nT]. The remaining six columns are zero.
;
; Source:
;     external/IDL_GEOPACK/ta16/get_ta16_params.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/ta16/spd_get_ta16_params.pro $
;-

pro spd_get_ta16_params,imf_tvar=imf_tvar,Np_tvar=Np_tvar,Vp_tvar=Vp_tvar,xind_tvar=xind_tvar, symh_tvar=symh_tvar, symc_tvar=symc_tvar,pressure_tvar=pressure_tvar, imf_yz=imf_yz, newname=newname,trange=trange,speed=speed,model=model

  COMPILE_OPT idl2
  model = 'ta16'
  if not keyword_set(trange) then tlims = timerange(/current) else tlims=trange

  ;identify the number of 5 minute time intervals in the specified range
  n = fix(tlims[1]-tlims[0],type=3)/300 +1
  ;the geopack parameter generating functions only work on 5 minute intervals

  ;construct a time array
  ntimes=dindgen(n)*300+tlims[0]

  if size(imf_tvar,/type) ne 7 then message,'imf_tvar must be a string'

  if tnames(imf_tvar) eq '' then message,'imf_tvar ('+imf_tvar+') must be a valid tplot variable'

  if keyword_set(imf_yz) then begin

    get_data,imf_tvar,data=d

    if n_elements(d) ne 2 then message,'Wrong format for imf_yz tvar'

    if tnames(d[0]) eq '' then message,'imf_tvar y component is invalid tplot variable'

    if tnames(d[1]) eq '' then message,'imf_tvar z component is invalid tplot variable'

    ; deflag Y component of the IMF
    tdeflag, d[0], 'linear', /overwrite
    get_data,d[0],data=dy

    imf_y_times = dy.x
    imf_y = interpol(dy.y,imf_y_times,ntimes)

    ; deflag Z component of the IMF
    tdeflag, d[1], 'linear', /overwrite
    get_data,d[1],data=dz

    imf_z_times = dz.x
    imf_z = interpol(dz.y,imf_z_times,ntimes)

  endif else begin
    ; deflag the IMF
    tdeflag, imf_tvar, 'linear', /overwrite
    get_data,imf_tvar,data=d

    imf_times = d.x
    imf_vec = d.y
    imf_y = interpol(imf_vec[*,1],imf_times,ntimes)
    imf_z = interpol(imf_vec[*,2],imf_times,ntimes)


  endelse

  ; Flags to tell if density or speed variables need to be processed
  den_flag = 0
  spd_flag = 0

  if (size(pressure_tvar,/type) ne 7) || (tnames(pressure_tvar) eq '') then begin
    den_flag = 1
    spd_flag = 1
  endif else if ((size(xind_tvar,/type) ne 7) || (tnames(xind_tvar) eq '')) then begin
    spd_flag = 1
  endif


  if den_flag then begin
    if size(Np_tvar,/type) ne 7 then message,'Np_tvar must be a string'

    if tnames(Np_tvar) eq '' then message,'Np_tvar ('+Np_tvar + ') must be a valid tplot variable'

    ; deflag solar wind density
    tdeflag, Np_tvar, 'linear', /overwrite

    get_data,Np_tvar,data=d

    wind_den_times = d.x
    wind_den = d.y
    den = interpol(wind_den,wind_den_times,ntimes)

  endif

  if spd_flag then begin
    if size(Vp_tvar,/type) ne 7 then message,'Vp_tvar must be a string'

    if tnames(Vp_tvar) eq '' then message,'Vp_tvar ('+Vp_tvar+') must be a valid tplot variable'

    ; deflag solar wind velocity
    tdeflag, Vp_tvar, 'linear', /overwrite
    get_data,Vp_tvar,data=d

    wind_spd_times = d.x

    if ~keyword_set(speed) then begin
      wind_spd = sqrt(total(d.y^2,2))
    endif else begin
      wind_spd = d.y
    endelse

    spd = interpol(wind_spd,wind_spd_times,ntimes)

  endif

  if (size(pressure_tvar,/type) eq 7) && (tnames(pressure_tvar) ne '') then begin

    ; deflag solar wind density
    tdeflag, pressure_tvar, 'linear', /overwrite

    get_data,pressure_tvar,data=d

    pram_times = d.x
    pram = interpol(d.y,pram_times,ntimes)
  endif else begin
    dprint,'Pressure variable not supplied, calculating from density and speed'
    ; Calculate pressure using default f_alpha (fraction of alpha particles)
    pram = spd_calc_pdyn(N_p=den,V_p=spd)
    ; No need to interpolate to ntimes here, since den and spd are already interpolated
  endelse

  if (size(xind_tvar,/type) eq 7) && (tnames(xind_tvar) ne '') then begin

    ; deflag index data
    tdeflag, xind_tvar, 'linear', /overwrite
    get_data,xind_tvar,data=d

    xind_times = d.x
    xind_vals = d.y

    xind = interpol(xind_vals,xind_times,ntimes)
  endif else begin
    ; Calculate N-index
    ; No need to interpolate to ntimes, since the imf, den, and spd are already interpolated
    dprint,'N-index variable not supplied, calculating from IMF and speed'
    xind = spd_omni2nindex(yimf=imf_y, zimf=imf_z, V_p=spd)
  endelse

  ; If symc is provided, use it, otherwise compute it from symh
  if ((size(symc_tvar,/type) eq 7) && (tnames(symc_tvar) ne '')) then begin
    get_data,symc_tvar,data=ds
  endif else if ((size(symh_tvar,/type) eq 7) && (tnames(symh_tvar) ne '')) then begin
    dprint,'SYM-HC variable not supplied, calculating from raw SYM-H and pressure'
    spd_symh2symc,symh=symh_tvar,pdyn=pram,times=ntimes,trange=tlims,newname=symh_tvar+'_cn',out=ds
    if n_elements(ds) eq 0 then return
  endif else begin
    dprint,'Supply a valid SYMC_TVAR or SYMH_TVAR.'
    return
  endelse
  sym_times = ds.x
  sym_y = ds.y
  sym_val = interpol(sym_y, sym_times, ntimes)

  ;
  ;help,sym_val

  par = {x:ntimes,y:[[pram],[sym_val],[xind],[imf_y],[dblarr(n)],[dblarr(n)],[dblarr(n)],[dblarr(n)],[dblarr(n)],[dblarr(n)]]}
  if not keyword_set(newname) then begin
    newname = model + '_par'
  endif

  store_data,newname,data=par

end
