;+
; Function:
;     spd_geopack_day_of_year
;
; Purpose:
;     Return the one-based Gregorian day of year used by CDF_EPOCH.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_day_of_year.pro $
;-

function spd_geopack_day_of_year, year, month, day
  compile_opt idl2
  ; GREG2JUL uses civil year -1 for 1 BCE, which CDF numbers as year 0.
  civil_year = long(year) - (year eq 0L)
  return, greg2jul(month, day, civil_year) - greg2jul(1L, 1L, civil_year) + 1L
end
