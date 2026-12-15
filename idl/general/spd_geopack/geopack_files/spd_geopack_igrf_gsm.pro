;+
; Procedure:
;     spd_geopack_igrf_gsm
;
; Purpose:
;     IGRF-14 main field in GSM coordinates. Replacement for GEOPACK_IGRF_GSM
;     of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_igrf_gsm, x, y, z, bx, by, bz
;
; Inputs:
;     x, y, z: GSM position (Earth radii). Scalars or arrays.
;
; Outputs:
;     bx, by, bz: Field (nT), with the dimensions of the inputs.
;
; Keywords:
;     epoch: CDF_EPOCH time (milliseconds), one value or one per position.
;         Each time sets the IGRF coefficients and frames for that position
;         (milliseconds included); the solar wind velocity of the last RECALC
;         call is kept. A single invalid EPOCH (nonfinite, fill value,
;         negative or beyond 9999-12-31 23:59:59.998) raises an error. In an
;         EPOCH array such an element gives a NaN field at that position and
;         does not change the state.
;     help: Print the calling sequence and return.
;
; Notes:
;     After an EPOCH array the saved state is that of the last position
;     with a valid EPOCH. A call that raises an error leaves the saved state
;     and the outputs as they were before the call. The IGRF date-limit
;     message is printed at most once per call.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_igrf_gsm.pro $
;-

pro spd_geopack_igrf_gsm, x, y, z, bx, by, bz, epoch=epoch, v08=v08, help=help
  compile_opt idl2

  if keyword_set(help) then begin
    print, 'SPD_GEOPACK_IGRF_GSM,x,y,z,bx,by,bz; EPOCH=epoch'
    return
  endif
  dims = spd_geopack_dims(x, y, z, epoch, count=count)
  xx = spd_geopack_components(x, count)
  yy = spd_geopack_components(y, count)
  zz = spd_geopack_components(z, count)
  field = dblarr(3, count)
  frame = keyword_set(v08) ? 6L : 4L
  saved = spd_geopack_state(/backup)
  catch, failure
  if failure ne 0 then begin
    catch, /cancel
    ; Leave the state as it was before the call.
    void = spd_geopack_state(restore = saved)
    message, /reissue_last
  endif
  if n_elements(epoch) le 1 then begin
    ; One state (the last RECALC, or one EPOCH) for all points: evaluate all
    ; points in one call.
    spd_geopack_prepare, epoch, 0L, v08=v08, reported=reported, /optional_gsw
    state = spd_geopack_state(v08=v08)
    if keyword_set(v08) && ~state.gsw_valid then $
      message, 'VGSE is aligned with the magnetic axis; GSW is undefined.'
    to_geo = transpose(state.frames[*, *, 0]) # state.frames[*, *, frame]
    position = transpose([[xx], [yy], [zz]])
    field[*] = spd_geopack_igrf_cartesian(position, to_geo, state.g, state.h)
  endif else for i = 0L, count-1L do begin
    ; One state per EPOCH element.
    if (i eq 0L) || (n_elements(epoch) gt 1) then begin
      if n_elements(epoch) gt 1 then begin
        if spd_geopack_epoch_invalid(spd_geopack_value(epoch, i)) then begin
          field[*, i] = !values.d_nan
          continue
        endif
      endif
      spd_geopack_prepare, epoch, i, v08=v08, reported=reported, /optional_gsw
      state = spd_geopack_state(v08=v08)
      ; GSW (2008 family) is undefined when the saved wind is aligned with the
      ; magnetic axis; its NaN frame gives NaN rows in an EPOCH array.
      if keyword_set(v08) && ~state.gsw_valid && (n_elements(epoch) le 1) then $
        message, 'VGSE is aligned with the magnetic axis; GSW is undefined.'
      to_geo = transpose(state.frames[*, *, 0]) # state.frames[*, *, frame]
    endif
    field[*, i] = spd_geopack_igrf_cartesian([xx[i], yy[i], zz[i]], to_geo, state.g, state.h)
  endfor
  catch, /cancel
  bx = spd_geopack_form(field[0, *], dims)
  by = spd_geopack_form(field[1, *], dims)
  bz = spd_geopack_form(field[2, *], dims)
end
