;+
; Function:
;     spd_geopack_epoch_invalid
;
; Purpose:
;     Identify a scalar CDF_EPOCH that cannot set a model date.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_epoch_invalid.pro $
;-

function spd_geopack_epoch_invalid, epoch
  compile_opt idl2
  if ~finite(epoch) then return, 1b
  ; The sign bit also identifies -0.0, which CDF decodes as 0000-00-00.
  ; MAX_EPOCH_BINARY in NASA CDF is 9999-12-31 23:59:59.998.
  return, (long64(double(epoch), 0) lt 0LL) || (epoch gt 315569519999998d0)
end
