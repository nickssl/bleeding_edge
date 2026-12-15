;+
; Procedure:
;     spd_geopack_dip
;
; Purpose:
;     Field of the centered geomagnetic dipole (degree-1 IGRF terms) in GSM
;     coordinates. Replacement for GEOPACK_DIP of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_dip, x, y, z, bx, by, bz
;
; Inputs:
;     x, y, z: GSM position (Earth radii). Scalars or arrays.
;
; Outputs:
;     bx, by, bz: Dipole field (nT), with the dimensions of the inputs.
;
; Keywords:
;     tilt: Dipole tilt (degrees). Default: the tilt of the legacy-family
;         state, set by RECALC or by the EPOCH keyword.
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
;     The position must not be the origin. After an EPOCH array the saved
;     state is that of the last position with a valid EPOCH. A call that
;     raises an error leaves the saved state and the outputs as they were
;     before the call. The IGRF date-limit message is printed at most once
;     per call.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_dip.pro $
;-

pro spd_geopack_dip, x, y, z, bx, by, bz, tilt=tilt, epoch=epoch, v08=v08, help=help
  compile_opt idl2

  if keyword_set(help) then begin
    print, 'SPD_GEOPACK_DIP,x,y,z,bx,by,bz; TILT=degrees,EPOCH=epoch'
    return
  endif
  dims = spd_geopack_dims(x, y, z, tilt, epoch, count=count)
  xx = spd_geopack_components(x, count)
  yy = spd_geopack_components(y, count)
  zz = spd_geopack_components(z, count)
  r2 = (xx*xx) + (yy*yy) + (zz*zz)
  if max(r2 eq 0d0) then message, 'Dipole field is undefined at the origin.'
  ; The 2008-family tilt is measured from the GSW X axis.
  needs_gsw = keyword_set(v08) && (n_elements(tilt) eq 0)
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
    angle = state.tilt
    moment = state.moment
  endif else begin
    angle = replicate(!values.d_nan, count)
    moment = replicate(!values.d_nan, count)
    for i = 0L, count-1L do begin
      if spd_geopack_epoch_invalid(spd_geopack_value(epoch, i)) then continue
      spd_geopack_prepare, epoch, i, v08=v08, reported=reported, /optional_gsw
      state = spd_geopack_state(v08=v08)
      angle[i] = state.tilt
      moment[i] = state.moment
    endfor
  endelse
  catch, /cancel
  if n_elements(tilt) gt 0 then angle = spd_geopack_components(tilt, count)*(!dpi/180d0)
  scale = moment/r2^2.5d0
  projection = 3d0*(xx*sin(angle) + zz*cos(angle))
  bx = spd_geopack_form(scale*(r2*sin(angle) - xx*projection), dims)
  by = spd_geopack_form(-scale*yy*projection, dims)
  bz = spd_geopack_form(scale*(r2*cos(angle) - zz*projection), dims)
end
