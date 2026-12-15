;+
; Procedure:
;     spd_geopack_prepare
;
; Purpose:
;     Recompute the state of a GEOPACK family for element INDEX of EPOCH
;     (CDF_EPOCH milliseconds), keeping the solar wind velocity of the last
;     RECALC call. Does nothing when EPOCH is undefined. An invalid EPOCH
;     element (spd_geopack_epoch_invalid) raises an error before the state
;     changes.
;
; Keywords:
;     v08, latest: Family to update (2008 family, or the family set last).
;     quiet: Suppress the IGRF date-limit and solar-ephemeris messages.
;     reported: In/out flag passed to spd_geopack_recalc_core. Pass the same
;         variable (initially undefined) for every element of a batch to
;         print the IGRF date-limit message at most once per call.
;     optional_gsw: Publish the state even when the saved wind leaves the
;         GSW frame undefined at this date; the state then has GSW_VALID = 0
;         and NaN GSW and 2008-family SM frames and tilt. Without it such a
;         date raises an error and the state is unchanged.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_prepare.pro $
;-

pro spd_geopack_prepare, epoch, index, v08 = v08, latest = latest, quiet = quiet, reported = reported, $
    optional_gsw = optional_gsw
  compile_opt idl2
  if n_elements(epoch) eq 0 then return
  ep = spd_geopack_value(epoch, index)
  if spd_geopack_epoch_invalid(ep) then message, 'EPOCH must be a valid CDF_EPOCH timestamp.'
  spd_geopack_epoch, ep, yy, doy, hh, mn, ss, ms, /breakdown_epoch, /doy
  ; An epoch changes the date. The wind defines GSW until the caller supplies
  ; a new velocity to RECALC_08. External models use the last selected family.
  state = spd_geopack_state(v08 = v08, latest = latest, mode = mode, /allow_unset)
  if n_elements(state) gt 0 then velocity = state.vgse
  ; Keep the CDF_EPOCH milliseconds. GEOPACK RECALC takes integer seconds and
  ; GEOPACK 11.2 discards them, so all samples within one second shared a
  ; rotation (Earth turns about 0.0042 degrees per second).
  spd_geopack_recalc_core, yy, doy, hh, mn, ss + ms/1000d0, v08 = mode, vgse = velocity, $
    quiet = quiet, reported = reported, optional_gsw = optional_gsw
end
