;+
; Procedure:
;     spd_symh2symc
;
; Purpose:
;     Store the pressure-corrected SYM-H index for TA16 on a five-minute grid.
;     Each result uses a seven-sample window centered on the current sample.
;
; Keywords:
;     *symh*: Name of the tplot SYM-H index [nT].
;     *pdyn*: Name of the tplot solar-wind dynamic pressure [nPa].
;     *times*: Unix times for numeric SYMH or PDYN arrays. Scalars are constant.
;     *out*: Return the five-minute index as an {x, y} structure. When OUT is
;            requested, supply NEWNAME as well to store a tplot variable.
;     *trange*: Start and end times in Unix seconds (default current SPEDAS range).
;     *newname*: Output tplot variable name (default symh + '_c').
;
; Notes:
;     Input time series are interpolated to the requested grid before
;     spd_geopack_getsymhc calculates the index. The first three and last three values are zero.
;
; Source:
;     external/IDL_GEOPACK/ta16/symh2symc.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/ta16/spd_symh2symc.pro $
;-

function spd_symh2symc_grid, input, times, grid
  compile_opt idl2
  if n_elements(input) eq 0 then return, !null
  if size(input,/type) eq 7 then begin
    if tnames(input) eq '' then return, !null
    source=input
  endif else begin
    if n_elements(input) eq 1 then return, replicate(double(input[0]),n_elements(grid))
    if n_elements(input) ne n_elements(times) then return, !null
    source={x:times, y:input}
  endelse
  tinterpol_mxn,source,grid,/ignore_nans,out=data,error=ok
  if ~ok then return, !null
  return, data.y
end

pro spd_symh2symc, symh=symh, pdyn=pdyn, trange=trange, newname=newname, times=times, out=out
  compile_opt idl2
  want_output=arg_present(out)
  out=!null
  if spd_ta16_supported() eq 0 then return
  if n_elements(newname) gt 0 then begin
    if size(newname,/type) ne 7 || size(newname,/n_dimensions) ne 0 || ~keyword_set(newname) then begin
      dprint,'NEWNAME must be a nonempty scalar tplot name.'
      return
    endif
  endif
  if n_elements(trange) eq 0 then tlims=timerange(/current) else tlims=trange
  n=long(tlims[1]-tlims[0])/300L+1L
  ntimes=dindgen(n)*300d0+tlims[0]
  index=spd_symh2symc_grid(symh,times,ntimes)
  pressure=spd_symh2symc_grid(pdyn,times,ntimes)
  if n_elements(index) ne n || n_elements(pressure) ne n then begin
    dprint,'SYM-H and pressure must be valid tplot names, scalars, or arrays matching TIMES.'
    return
  endif
  spd_geopack_getsymhc,index,pressure,symc
  out={x:ntimes,y:symc}
  if ~want_output && n_elements(newname) eq 0 && size(symh,/type) eq 7 then newname=symh+'_c'
  if n_elements(newname) gt 0 then store_data,newname,data=out,dlimits={ysubtitle:'[nT]'}
end
