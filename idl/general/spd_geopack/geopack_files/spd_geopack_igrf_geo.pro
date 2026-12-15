;+
; Procedure:
;     spd_geopack_igrf_geo
;
; Purpose:
;     IGRF-14 main field in geographic spherical components. Replacement for
;     GEOPACK_IGRF_GEO of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_igrf_geo, r, theta, phi, br, btheta, bphi
;
; Inputs:
;     r: Geocentric distance (Earth radii, 6371.2 km). A finite radius
;         must be positive. A nonfinite radius gives three NaNs at that point.
;     theta, phi: Geographic colatitude and east longitude (radians, or
;         degrees with /DEGREE).
;
; Outputs:
;     br, btheta, bphi: Radial, southward and eastward field (nT).
;
; Keywords:
;     degree: THETA and PHI are in degrees.
;     epoch: CDF_EPOCH time (milliseconds), one value or one per position.
;         Each time sets the IGRF coefficients and frames for that position
;         (milliseconds included); the solar wind velocity of the last RECALC
;         call is kept. A single invalid EPOCH (nonfinite, fill value,
;         negative or beyond 9999-12-31 23:59:59.998) raises an error. In an
;         EPOCH array such an element gives three NaNs at that point and
;         does not change the state.
;     help: Print the calling sequence and return.
;
; Notes:
;     The date is set by spd_geopack_recalc or EPOCH. As in GEOPACK, the
;     coefficients are interpolated with (day of year - 1)/365.25 and the
;     expansion is truncated at degree 3 + 30/fix(r + 2) (13 at most).
;     The geographic field needs only the coefficients. In the 2008 family
;     an EPOCH date at which the saved solar wind direction is parallel or
;     antiparallel to the magnetic axis still gives the field; the state
;     saved for that date then marks GSW as undefined (GSW_VALID = 0, NaN
;     GSW and SM frames and tilt), so later calls that need GSW without a
;     new time or RECALC_08 raise an error or return NaN.
;     After an EPOCH array the saved state is that of the last point with a
;     valid EPOCH. A call that raises an error (for example a nonpositive
;     finite radius) leaves the saved state and the outputs as they were
;     before the call. The IGRF date-limit message is printed at most once
;     per call.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_igrf_geo.pro $
;-

pro spd_geopack_igrf_geo,r,theta,phi,br,bt,bp,degree=degree,epoch=epoch,v08=v08,help=help
  compile_opt idl2
  if keyword_set(help) then begin
    print,'SPD_GEOPACK_IGRF_GEO,r,theta,phi,br,btheta,bphi; /DEGREE,EPOCH=epoch'
    return
  endif
  dims = spd_geopack_dims(r, theta, phi, epoch, count=count)
  unit = keyword_set(degree) ? !dpi/180d0 : 1d0
  radius = spd_geopack_components(r, count)
  colat = spd_geopack_components(theta, count)*unit
  lon = spd_geopack_components(phi, count)*unit
  radial = dblarr(count)
  south = dblarr(count)
  east = dblarr(count)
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
    ; points in one call. Geographic output uses only the coefficients.
    spd_geopack_prepare, epoch, 0L, v08=v08, reported=reported, /optional_gsw
    state = spd_geopack_state(v08=v08)
    spd_geopack_igrf_point, radius, colat, lon, state.g, state.h, radial, south, east
    radial = [radial]
    south = [south]
    east = [east]
  endif else for i = 0L, count-1L do begin
    ; One state per EPOCH element.
    if (i eq 0L) || (n_elements(epoch) gt 1) then begin
      if n_elements(epoch) gt 1 then begin
        if spd_geopack_epoch_invalid(spd_geopack_value(epoch, i)) then begin
          radial[i] = !values.d_nan
          south[i] = !values.d_nan
          east[i] = !values.d_nan
          continue
        endif
      endif
      ; Geographic output uses only the coefficients, not the GSW frame.
      spd_geopack_prepare, epoch, i, v08=v08, reported=reported, /optional_gsw
      state = spd_geopack_state(v08=v08)
    endif
    spd_geopack_igrf_point, radius[i], colat[i], lon[i], state.g, state.h, a, b, c
    radial[i] = a
    south[i] = b
    east[i] = c
  endfor
  catch, /cancel
  br = spd_geopack_form(radial, dims)
  bt = spd_geopack_form(south, dims)
  bp = spd_geopack_form(east, dims)
end
