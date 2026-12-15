;+
; Procedure:
;     spd_geopack_check_calendar
;
; Purpose:
;     Check all supplied calendar components before converting them to
;     integers or updating the state for the first time in a batch.
;     A nonfinite supplied component raises an error.
;
; Calling Sequence:
;     spd_geopack_check_calendar, year, month, day, hour, minute, second, msec
;     spd_geopack_check_calendar, year, doy, hour, minute, second, msec, /doy
;
; Keywords:
;     doy: The second argument is the day of year; the remaining arguments
;         move one position forward.
;     count: Number of times (the largest element count of the components).
;     valid: Output byte array, one element per time: 1 where every supplied
;         component lies in its range. Ranges apply to the integer part
;         (floor) of each value: year 0-9999 (the CDF_EPOCH range; year 0 is
;         1 BCE), month 1-12, day 1 to the length of that Gregorian month,
;         day of year 1-365 or 1-366, hour 0-23, minute and second 0-59 and
;         msec 0-999. Omitted components take the defaults month 1, day 1
;         and zero time, which are valid.
;     calendar_only: Check only year, month, day and day of year; any finite
;         hour, minute, second and msec are accepted.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_check_calendar.pro $
;-

pro spd_geopack_check_calendar, year, a, b, c, d, e, f, doy = doy, count = count, valid = valid, $
    calendar_only = calendar_only
  compile_opt idl2
  foreach component, list(year, a, b, c, d, e, f) do begin
    if n_elements(component) gt 0 && min(finite(double(component))) eq 0 then $
      message, 'Supplied calendar components must be finite.'
  endforeach
  if ~arg_present(valid) then return
  count = max([n_elements(year), n_elements(a), n_elements(b), n_elements(c), $
    n_elements(d), n_elements(e), n_elements(f)])
  if count eq 0 then begin
    valid = bytarr(0)
    return
  endif
  ; Integer parts of the components, one per time.
  ; Clip before FLOOR so that huge values stay out of range without an
  ; integer-conversion overflow.
  yy = floor((spd_geopack_components(year, count) > (-1d9)) < 1d9, /l64)
  if keyword_set(doy) then begin
    clock = list(b, c, d, e)
  endif else clock = list(c, d, e, f)
  leap = ((yy mod 4LL) eq 0LL) and (((yy mod 100LL) ne 0LL) or ((yy mod 400LL) eq 0LL))
  valid = (yy ge 0LL) and (yy le 9999LL)
  if keyword_set(doy) then begin
    if n_elements(a) gt 0 then begin
      dd = floor((spd_geopack_components(a, count) > (-1d9)) < 1d9, /l64)
      valid and= (dd ge 1LL) and (dd le 365LL + leap)
    endif
  endif else begin
    mm = replicate(1LL, count)
    if n_elements(a) gt 0 then mm = floor((spd_geopack_components(a, count) > (-1d9)) < 1d9, /l64)
    month_ok = (mm ge 1LL) and (mm le 12LL)
    valid and= month_ok
    if n_elements(b) gt 0 then begin
      lengths = [31LL, 28LL, 31LL, 30LL, 31LL, 30LL, 31LL, 31LL, 30LL, 31LL, 30LL, 31LL]
      dim = lengths[((mm-1LL) > 0LL) < 11LL] + (leap and (mm eq 2LL))
      dd = floor((spd_geopack_components(b, count) > (-1d9)) < 1d9, /l64)
      valid and= (dd ge 1LL) and (dd le dim)
    endif
  endelse
  if ~keyword_set(calendar_only) then begin
    limits = [23LL, 59LL, 59LL, 999LL]
    for k = 0L, 3L do begin
      if n_elements(clock[k]) gt 0 then begin
        value = floor((spd_geopack_components(clock[k], count) > (-1d9)) < 1d9, /l64)
        valid and= (value ge 0LL) and (value le limits[k])
      endif
    endfor
  endif
  valid = byte(valid)
end
