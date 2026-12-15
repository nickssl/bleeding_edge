;+
; Procedure:
;     spd_geopack_conv_coord
;
; Purpose:
;     Rotate Cartesian vectors between the geocentric frames GEO, MAG, GEI,
;     SM, GSM and GSE initialized by spd_geopack_recalc. Replacement for
;     GEOPACK_CONV_COORD of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_conv_coord, x0, y0, z0, x1, y1, z1, /from_geo, /to_gsm
;
; Inputs:
;     x0, y0, z0: Vector components in the input frame. Scalars or arrays.
;
; Outputs:
;     x1, y1, z1: Vector components in the output frame, with the dimensions
;         of the inputs.
;
; Keywords:
;     from_geo, from_mag, from_gei, from_sm, from_gsm, from_gse: Input frame
;         (set exactly one).
;     to_geo, to_mag, to_gei, to_sm, to_gsm, to_gse: Output frame (set
;         exactly one).
;     epoch: CDF_EPOCH time (milliseconds), one value or one per position.
;         Each time sets the IGRF coefficients and frames for that position
;         (milliseconds included); the solar wind velocity of the last RECALC
;         call is kept. A single invalid EPOCH (nonfinite, fill value,
;         negative or beyond 9999-12-31 23:59:59.998) raises an error. In an
;         EPOCH array such an element gives NaN components in its row and
;         does not change the state.
;     help: Print the calling sequence and return.
;
; Notes:
;     GSW is available only through spd_geopack_conv_coord_08.
;     After an EPOCH array the saved state is that of the last row with a
;     valid EPOCH. A call that raises an error leaves the saved state and
;     the output variables as they were before the call. The IGRF date-limit
;     message is printed at most once per call.
;     In the 2008 family, GSW and SM depend on the saved solar wind
;     direction. If it is parallel or antiparallel to the magnetic axis at
;     the date of a row, rows that use GSW or SM are NaN (an error for a
;     single time); conversions among the other frames are unaffected.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_conv_coord.pro $
;-

pro spd_geopack_conv_coord, x, y, z, u, v, w, from_geo=fg, from_mag=fm, $
  from_gei=fi, from_sm=fs, from_gsm=fx, from_gse=fe, from_gsw=fw, $
  to_geo=tg, to_mag=tm, to_gei=ti, to_sm=ts, to_gsm=tx, to_gse=te, $
  to_gsw=tw, epoch=epoch, v08=v08, help=help
  compile_opt idl2

  if keyword_set(help) then begin
    print, 'SPD_GEOPACK_CONV_COORD,x,y,z,u,v,w,/FROM_GEO,/TO_GSM; GEO MAG GEI SM GSM GSE GSW; EPOCH=epoch'
    return
  endif
  src = where([keyword_set(fg), keyword_set(fm), keyword_set(fi), keyword_set(fs), $
    keyword_set(fx), keyword_set(fe), keyword_set(fw)], ns)
  dst = where([keyword_set(tg), keyword_set(tm), keyword_set(ti), keyword_set(ts), $
    keyword_set(tx), keyword_set(te), keyword_set(tw)], nt)
  if (ns ne 1) || (nt ne 1) then message, 'Specify exactly one FROM and one TO coordinate system.'
  if ~keyword_set(v08) && ((src[0] eq 6) || (dst[0] eq 6)) then $
    message, 'GSW requires SPD_GEOPACK_CONV_COORD_08.'
  dims = spd_geopack_dims(x, y, z, epoch, count=count)
  vectors = dblarr(3, count)
  vectors[0, *] = spd_geopack_components(x, count)
  vectors[1, *] = spd_geopack_components(y, count)
  vectors[2, *] = spd_geopack_components(z, count)
  ; In the 2008 family SM is built on the GSW Y axis.
  needs_gsw = keyword_set(v08) && (max([src[0], dst[0]] eq 3) || max([src[0], dst[0]] eq 6))
  saved = spd_geopack_state(/backup)
  catch, failure
  if failure ne 0 then begin
    catch, /cancel
    ; Leave the state as it was before the call.
    void = spd_geopack_state(restore = saved)
    message, /reissue_last
  endif
  if n_elements(epoch) le 1 then begin
    spd_geopack_prepare, epoch, 0L, v08=v08, /optional_gsw
    state = spd_geopack_state(v08=v08)
    if needs_gsw && ~state.gsw_valid then message, 'VGSE is aligned with the magnetic axis; GSW is undefined.'
    rotation = transpose(state.frames[*, *, dst[0]]) # state.frames[*, *, src[0]]
    vectors = rotation # vectors
  endif else begin
    for i = 0L, count-1L do begin
      if spd_geopack_epoch_invalid(spd_geopack_value(epoch, i)) then begin
        vectors[*, i] = !values.d_nan
        continue
      endif
      spd_geopack_prepare, epoch, i, v08=v08, reported=reported, /optional_gsw
      state = spd_geopack_state(v08=v08)
      rotation = transpose(state.frames[*, *, dst[0]]) # state.frames[*, *, src[0]]
      vectors[*, i] = rotation # vectors[*, i]
    endfor
  endelse
  catch, /cancel
  u = spd_geopack_form(vectors[0, *], dims)
  v = spd_geopack_form(vectors[1, *], dims)
  w = spd_geopack_form(vectors[2, *], dims)
end
