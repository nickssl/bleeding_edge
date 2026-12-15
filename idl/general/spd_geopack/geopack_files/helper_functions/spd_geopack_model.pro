;+
; Procedure:
;     spd_geopack_model
;
; Purpose:
;     Common driver of the external field procedures (spd_geopack_t89, ...,
;     spd_geopack_ta16): broadcast positions, parameters and tilt, set the
;     tilt (TILT keyword in degrees, or the state of the last RECALC or of
;     EPOCH), validate the inputs and call the model routine: once for all valid
;     points (T89, T96, T01, TS04, TA15), or point by point (TS07, TA16).
;
; Calling Sequence:
;     spd_geopack_model, model, parameters, x, y, z, bx, by, bz, tilt=, epoch=,
;         storm=, quiet=, iopgen=, iopt=, iopb=, iopr=, help=
;
; Notes:
;     Invalid rows give NaN field components for that row only, so one gap
;     in a batch does not lose the other rows: a nonfinite position or tilt,
;     an invalid EPOCH used to set the tilt, a nonfinite PARMOD entry used by
;     the model, PARMOD[0] (Pdyn) <= 0, or a negative TA15 coupling index.
;     Rows rejected for a nonpositive Pdyn or a negative TA15 index are
;     counted in one informational message per call (suppressed by QUIET).
;     Wrong shapes, invalid keywords and invalid T89 IOPT values still raise
;     an error for the whole call.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_model.pro $
;-

pro spd_geopack_model, model, parameters, x, y, z, bx, by, bz, tilt=tilt, epoch=epoch, $
  storm=storm, quiet=quiet, iopgen=iopgen, iopt=iopt, iopb=iopb, iopr=iopr, help=help
  compile_opt idl2

  if keyword_set(help) then begin
    print, 'spd_geopack_'+strlowcase(model)+',par,x,y,z,bx,by,bz,TILT=tilt,EPOCH=epoch'
    print, 'Positions: RE; field: nT; TILT: degrees; EPOCH: CDF_EPOCH milliseconds.'
    return
  endif
  if model eq 'T89' then begin
    if n_elements(parameters) eq 0 then message, 'T89 IOPT is required.'
    dims = spd_geopack_dims(x, y, z, epoch, tilt, parameters, count=count)
    spd_geopack_t89_check_iopt, parameters
  endif else begin
    dims = spd_geopack_dims(x, y, z, epoch, tilt, count=count)
    rows = spd_geopack_parmod_rows(parameters)
    if (count eq 1L) && (rows gt 1L) then begin
      count = rows
      dims = [rows]
    endif
    if rows ne 1 && rows ne count then message, 'Parameter and coordinate array lengths do not agree.'
    if rows eq 1 then par = reform(double(parameters), 10) else matrix = double(parameters)
  endelse
  ; Only validate PARMOD entries consumed by the selected model.
  case model of
    'T01': ndriver = 6L
    'TS04': ndriver = 10L
    'TS07': ndriver = 1L
    else: ndriver = 4L
  endcase

  options = spd_geopack_source_options(model, iopgen, iopt, iopb, iopr)
  if keyword_set(storm) && ~keyword_set(quiet) then message, /informational, $
    'T01 storm version is retained for compatibility and is no longer maintained.'
  ta15 = model eq 'TA15B' || model eq 'TA15N'
  if ta15 then begin
    index = (rows eq 1) ? par[3] : matrix[*, 3]
    spd_geopack_ta15_check_index, model, index, quiet=quiet
  endif

  xc = spd_geopack_components(x, count)
  yc = spd_geopack_components(y, count)
  zc = spd_geopack_components(z, count)
  explicit_tilt = n_elements(tilt) gt 0
  if explicit_tilt then angles = spd_geopack_components(tilt, count)*(!dpi/180d0)
  field = replicate(!values.d_nan, 3, count)
  nonpositive = 0L
  negative_index = 0L

  ; ---- Rows whose time is usable. An invalid epoch leaves its row NaN. T96
  ; also propagates a supplied missing epoch when TILT sets the field angle,
  ; as GEOPACK 11.2 does.
  timeok = replicate(1b, count)
  if n_elements(epoch) gt 0 && (~explicit_tilt || model eq 'T96') then begin
    if n_elements(epoch) eq 1 then begin
      if spd_geopack_epoch_invalid(spd_geopack_value(epoch, 0L)) then timeok[*] = 0b
    endif else for k = 0L, count-1L do $
      timeok[k] = ~spd_geopack_epoch_invalid(spd_geopack_value(epoch, k))
  endif

  ; ---- Dipole tilt (radians): one value shared by all rows, or one per row.
  if explicit_tilt then begin
    ps = (n_elements(tilt) eq 1) ? angles[0] : angles
  endif else if n_elements(epoch) gt 1 then begin
    ; One state per time, set in row order so that the state saved at the
    ; end is that of the last valid row. A date where the saved wind leaves
    ; GSW undefined gives a NaN tilt, so only that row is NaN. One IGRF date
    ; message per call.
    ps = replicate(!values.d_nan, count)
    for k = 0L, count-1L do begin
      if ~timeok[k] then continue
      spd_geopack_prepare, epoch, k, /latest, quiet=quiet, reported=reported, /optional_gsw
      ps[k] = (spd_geopack_state(/latest)).tilt
    endfor
  endif else begin
    ; No EPOCH (the state of the last RECALC) or one EPOCH for all rows.
    ps = !values.d_nan
    if timeok[0] then begin
      spd_geopack_prepare, epoch, 0L, /latest, quiet=quiet, reported=reported, /optional_gsw
      state = spd_geopack_state(/latest)
      if n_elements(epoch) eq 0 && ~state.gsw_valid then $
        message, 'VGSE of the last RECALC_08 is aligned with the magnetic axis; GSW and the tilt are undefined.'
      ps = state.tilt
    endif
  endelse

  ; ---- Valid rows: usable time, finite position and tilt, finite PARMOD
  ; entries used by the model, Pdyn > 0 and (TA15) a nonnegative index.
  ; Rows rejected for Pdyn or the index are counted for the message below.
  good = timeok and finite(xc) and finite(yc) and finite(zc) and finite(ps)
  if model ne 'T89' then begin
    if rows gt 1 then begin
      for d = 0L, ndriver-1L do good = good and finite(matrix[*, d])
      pdyn = matrix[*, 0]
    endif else begin
      ; Scalar FINITE avoids spurious IEEE flags for a vector holding a quiet NaN.
      valid = 1b
      for d = 0L, ndriver-1L do if ~finite(par[d]) then valid = 0b
      good = good and valid
      pdyn = replicate(par[0], count)
    endelse
    check = where(good, ncheck)
    if ncheck gt 0 then begin
      low = where(pdyn[check] le 0d0, nlow)
      if nlow gt 0 then begin
        nonpositive = nlow
        good[check[low]] = 0b
      endif
    endif
    if ta15 then begin
      index = (rows gt 1) ? matrix[*, 3] : replicate(par[3], count)
      check = where(good, ncheck)
      if ncheck gt 0 then begin
        low = where(index[check] lt 0d0, nlow)
        if nlow gt 0 then begin
          negative_index = nlow
          good[check[low]] = 0b
        endif
      endif
    endif
  endif

  ; ---- Evaluate the model at the valid rows.
  w = where(good, ng)
  if ng gt 0 then begin
    if model eq 'TS07' || model eq 'TA16' then begin
      ; TS07 and TA16 evaluate one point at a time, vectorized over their
      ; basis functions; their caches keep the tilt- and PARMOD-dependent
      ; weights while those do not change.
      if model eq 'TA16' then config = spd_geopack_config()
      foreach k, w do begin
        if rows gt 1 then par = reform(matrix[k, *], 10)
        pk = (n_elements(ps) eq 1) ? ps : ps[k]
        if model eq 'TS07' then spd_geopack_ts07_field, options, par, pk, xc[k], yc[k], zc[k], fx, fy, fz $
          else spd_geopack_ta16_field, config.ta16version, par, pk, xc[k], yc[k], zc[k], fx, fy, fz
        field[*, k] = [fx, fy, fz]
      endforeach
    endif else begin
      ; The other models take all points in one call: positions and tilt
      ; as arrays (or a shared tilt), PARMOD as one shared 10-element vector
      ; or an [n,10] array with one row per point.
      ; A single row is passed as scalars (the case of field-line tracing).
      xs = (ng eq 1) ? xc[w[0]] : xc[w]
      ys = (ng eq 1) ? yc[w[0]] : yc[w]
      zs = (ng eq 1) ? zc[w[0]] : zc[w]
      pss = (n_elements(ps) eq 1) ? ps[0] : ((ng eq 1) ? ps[w[0]] : ps[w])
      if model eq 'T89' then begin
        kp = (n_elements(parameters) eq 1) ? long(parameters[0]) : $
          ((ng eq 1) ? long(parameters[w[0]]) : long(parameters[w]))
      endif else begin
        if rows gt 1 then begin
          parw = matrix[w, *]
          if ng eq 1 then parw = reform(parw, 10)
        endif else parw = par
      endelse
      case model of
        'T89': spd_geopack_t89_field, kp, xs, ys, zs, fx, fy, fz, ps=pss
        'T96': spd_geopack_t96_field, parw, xs, ys, zs, fx, fy, fz, ps=pss
        'T01': begin
          if keyword_set(storm) then spd_geopack_t01s_field, parw, xs, ys, zs, fx, fy, fz, ps=pss $
            else spd_geopack_t01_field, parw, xs, ys, zs, fx, fy, fz, ps=pss
        end
        'TS04': spd_geopack_ts04_field, parw, xs, ys, zs, fx, fy, fz, ps=pss, options=options
        'TA15B': spd_geopack_ta15_field, 'B', parw, pss, xs, ys, zs, fx, fy, fz
        'TA15N': spd_geopack_ta15_field, 'N', parw, pss, xs, ys, zs, fx, fy, fz
        else: message, 'Unknown external field model: '+model
      endcase
      field[0, w] = reform(fx, 1, ng)
      field[1, w] = reform(fy, 1, ng)
      field[2, w] = reform(fz, 1, ng)
    endelse
  endif
  if ~keyword_set(quiet) then begin
    if nonpositive gt 0 then message, /informational, strtrim(nonpositive, 2) + $
      ' row(s) with solar wind pressure PARMOD[0] <= 0 set to NaN.'
    if negative_index gt 0 then message, /informational, strtrim(negative_index, 2) + $
      ' row(s) with a negative ' + model + ' coupling index set to NaN.'
  endif
  bx = spd_geopack_form(field[0, *], dims)
  by = spd_geopack_form(field[1, *], dims)
  bz = spd_geopack_form(field[2, *], dims)
end
