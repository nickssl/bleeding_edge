;+
; Function:
;     spd_geopack_state
;
; Purpose:
;     Store (SET) or return the state of the 2005 or 2008 (V08) GEOPACK
;     family; LATEST selects the family initialized last.
;
; Keywords:
;     backup: Return a HASH with the complete saved state of both families
;         and the last selected family, for a later RESTORE.
;     restore: A HASH from BACKUP. Restore exactly that saved state
;         (including families that were not yet initialized) and return !NULL.
;         Batch routines use BACKUP and RESTORE so that a call that raises an
;         error leaves the state as it was before the call.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_state.pro $
;-

function spd_geopack_state, v08 = v08, set = set, latest = latest, mode = mode, allow_unset = allow_unset, $
    backup = backup, restore = restore
  compile_opt idl2
  common spd_geopack_core_common, oldstate, newstate, lastmode
  if keyword_set(backup) then begin
    saved = hash()
    if n_elements(oldstate) ne 0 then saved['old'] = oldstate
    if n_elements(newstate) ne 0 then saved['new'] = newstate
    if n_elements(lastmode) ne 0 then saved['last'] = lastmode
    return, saved
  endif
  if isa(restore, 'HASH') then begin
    oldstate = restore.haskey('old') ? restore['old'] : !null
    newstate = restore.haskey('new') ? restore['new'] : !null
    lastmode = restore.haskey('last') ? restore['last'] : !null
    return, !null
  endif
  if n_elements(set) ne 0 then begin
    if keyword_set(v08) then newstate = set else oldstate = set
    lastmode = keyword_set(v08)
  endif
  mode = keyword_set(v08)
  if keyword_set(latest) && (n_elements(lastmode) ne 0) then mode = lastmode
  if mode then begin
    if n_elements(newstate) eq 0 then begin
      if keyword_set(allow_unset) then return, !null
      message, 'Call SPD_GEOPACK_RECALC_08 first.'
    endif
    return, newstate
  endif
  if n_elements(oldstate) eq 0 then begin
    if keyword_set(allow_unset) then return, !null
    message, 'Call SPD_GEOPACK_RECALC first.'
  endif
  return, oldstate
end
