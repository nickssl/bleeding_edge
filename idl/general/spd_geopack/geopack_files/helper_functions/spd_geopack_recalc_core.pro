;+
; Procedure:
;     spd_geopack_igrf_coeff
;
; Purpose:
;     Interpolate the official IAGA IGRF-14 coefficients at the requested
;     date and include the Schmidt quasi-normalization in the returned G and H.
;     Both coordinate families use the same geographic magnetic field.
;
; Notes:
;     The table helper_functions/coef/spd_geo_coef_igrf14.dat is read once
;     per session. Blank lines, lines starting with '#' and the two column
;     header lines (first field 'c/s' or 'g/h') are skipped. Every other line
;     must be a coefficient row: 'g' or 'h', degree n (1-13), order m (0-n;
;     1-n for 'h') and 27 decimal numbers (26 epochs 1900-2025 and the
;     secular variation), all finite. Each of the 195 (kind, n, m) rows must
;     occur exactly once. Any other content raises an error, closes the file
;     and leaves no table cached, so a later call reads the file again.
;     QUIET suppresses the date-limit message; with REPORTED (in/out) the
;     message is printed only while REPORTED is unset, and REPORTED is then
;     set, so a batch can report once.
;-

pro spd_geopack_igrf_read_table, filename, coefficients
  compile_opt idl2
  coefficients = dblarr(2, 14, 14, 27)
  seen = bytarr(2, 14, 14)
  number = '^[+-]?([0-9]+(\.[0-9]*)?|\.[0-9]+)([eEdD][+-]?[0-9]+)?$'
  lun = -1L
  catch, failure
  if failure ne 0 then begin
    catch, /cancel
    if lun gt 0 then free_lun, lun
    message, /reissue_last
  endif
  openr, lun, filename, /get_lun
  line = ''
  row = 0L
  while ~eof(lun) do begin
    readf, lun, line
    row++
    text = strtrim(line, 2)
    if (text eq '') || (strmid(text, 0, 1) eq '#') then continue
    fields = strsplit(text, /extract)
    if (fields[0] eq 'c/s') || (fields[0] eq 'g/h') then continue
    where_text = ' (' + file_basename(filename) + ', line ' + strtrim(row, 2) + ').'
    if (fields[0] ne 'g') && (fields[0] ne 'h') then message, 'Unrecognized IGRF table line' + where_text
    if n_elements(fields) ne 30 then message, 'IGRF table row must have 30 fields' + where_text
    if ~stregex(fields[1], '^[0-9]+$', /boolean) || ~stregex(fields[2], '^[0-9]+$', /boolean) then $
      message, 'Invalid IGRF degree or order' + where_text
    kind = long(fields[0] eq 'h')
    n = long(fields[1])
    m = long(fields[2])
    if (n lt 1L) || (n gt 13L) || (m gt n) || (m lt kind) then message, 'Invalid IGRF degree or order' + where_text
    if seen[kind, n, m] then message, 'Duplicate IGRF coefficient row' + where_text
    values = fields[3:*]
    if min(stregex(values, number, /boolean)) eq 0 then message, 'Invalid number in IGRF table' + where_text
    values = double(values)
    if min(finite(values)) eq 0 then message, 'Invalid number in IGRF table' + where_text
    coefficients[kind, n, m, *] = values
    seen[kind, n, m] = 1b
  endwhile
  free_lun, lun
  lun = -1L
  catch, /cancel
  ; g(n,m) for 0 <= m <= n and h(n,m) for 1 <= m <= n, n = 1-13: 195 rows.
  expected = 0L
  for n = 1L, 13L do expected += 2L*n + 1L
  if long(total(seen)) ne expected then message, 'IGRF table ' + file_basename(filename) + ' has ' + $
    strtrim(long(total(seen)), 2) + ' of ' + strtrim(expected, 2) + ' coefficient rows.'
end

pro spd_geopack_igrf_coeff, year, doy, g, h, quiet=quiet, reported=reported
  compile_opt idl2
  common spd_geopack_iaga_igrf14, table, schmidt
  if n_elements(table) eq 0 then begin
    path = file_dirname(routine_filepath('spd_geopack_igrf_coeff'))
    filename = filepath('spd_geo_coef_igrf14.dat', root_dir = path, subdirectory = 'coef')
    spd_geopack_igrf_read_table, filename, coefficients
    ; Publish the cache only after the whole table has been validated.
    table = coefficients
  endif
  ; GEOPACK RECALC interpolates with whole days and a 365.25-day year.
  requested_date = double(year) + (double(doy)-1d0)/365.25d0
  date = (requested_date > 1900d0) < 2030d0
  if (date ne requested_date) && ~keyword_set(quiet) && ~keyword_set(reported) then begin
    message, 'IGRF date outside 1900.0-2030.0. Using coefficients for ' + $
      strtrim(string(date, format='(F6.1)'), 2) + '.', /informational
    reported = 1b
  endif
  if date ge 2025d0 then begin
    gh = table[*, *, *, 25]+(date-2025d0)*table[*, *, *, 26]
  endif else begin
    index = long(floor((date-1900d0)/5d0))
    f = (date-(1900d0+5d0*index))/5d0
    gh = (1d0-f)*table[*, *, *, index]+f*table[*, *, *, index+1]
  endelse
  g = reform(gh[0, *, *], 14, 14)
  h = reform(gh[1, *, *], 14, 14)
  if n_elements(schmidt) eq 0 then begin
    ; Leading coefficients of the Schmidt quasi-normalized Legendre basis.
    ; P_n has leading term (2n)! / (2^n (n!)^2); differentiating m times
    ; introduces the order-dependent factorial ratio.
    schmidt = dblarr(14, 14)
    for n = 1L, 13L do begin
      orders = lindgen(n+1)
      leading = factorial(2L*n) / (2d0^n * factorial(n)^2)
      schmidt[n, 0:n] = leading * factorial(n) * sqrt((1d0 + (orders gt 0)) / $
        (factorial(n-orders) * factorial(n+orders)))
    endfor
  endif
  g *= schmidt
  h *= schmidt
end

;+
; Procedure:
;     spd_geopack_recalc_core
;
; Purpose:
;     Compute the GEOPACK state for one time and solar wind velocity: IGRF
;     coefficients, dipole moment and tilt, and the GEO, MAG, GEI, SM, GSM,
;     GSE and GSW frames (unit vectors in GEI). The state is stored for the
;     2005 family, or with /V08 for the 2008 family. SKIP_MISSING_WIND
;     returns a NaN tilt for a nonfinite or zero wind or a singular GSW
;     frame in a series, preserving the last valid state.
;
; Keywords:
;     quiet: Suppress the IGRF date-limit and solar-ephemeris messages.
;     reported: In/out flag. The IGRF date-limit message is printed only
;         while it is unset, and it is then set; a caller that passes the
;         same variable for every row of a batch reports once per call.
;     optional_gsw: For the 2008 family, publish the state even when the
;         wind is parallel or antiparallel to the magnetic axis. The GSW and
;         (2008) SM frames are then NaN, the tilt is NaN and GSW_VALID is 0.
;         Without it such a wind raises an error (or, with SKIP_MISSING_WIND,
;         returns a NaN tilt without publishing).
;
; Notes:
;     The state structure holds TILT (radians), MOMENT, FRAMES (GEO, MAG,
;     GEI, SM, GSM, GSE, GSW unit vectors in GEI), G, H, YEAR, DOY, VGSE and
;     GSW_VALID (1 when the GSW frame, and for /V08 the SM frame and tilt,
;     are defined).
;     Hour, minute and second may lie outside their usual ranges (for example
;     hour 24, or seconds of the day). They are carried into the date once,
;     before both the IGRF coefficients and the solar position are computed,
;     so both use the same day; the normalized year must lie in 0-9999.
;     Year 0 is 1 BCE, as in CDF_EPOCH.
;
; References:
;     RECALC, RECALC_08 and SUN_08 of GEOPACK (Geopack-2008_dp.for), N. A.
;     Tsyganenko; the solar ephemeris follows Russell (1971), Cosmic
;     Electrodynamics, 2, 184-196 (original code by G. D. Mead).
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_recalc_core.pro $
;-

pro spd_geopack_recalc_core, year_in, doy_in, hour, minute, second, vgse = vgse, v08 = v08, tilt = tilt, $
    skip_missing_wind = skip_missing_wind, quiet = quiet, reported = reported, optional_gsw = optional_gsw
  compile_opt idl2
  common spd_geopack_sun_notice, extrapolation_reported

  wind = [-400d0, 0d0, 0d0]
  case n_elements(vgse) of
    0:
    1: wind[0] = double(vgse[0])
    3: wind = reform(double(vgse), 3)
    else: message, 'VGSE must have one or three elements per time.'
  endcase
  speed = !values.d_nan
  if min(finite(wind)) then speed = sqrt(total(wind*wind, /double))
  if ~finite(speed) then begin
    if ~keyword_set(skip_missing_wind) then message, 'VGSE components and speed must be finite.'
    tilt = !values.d_nan
    return
  endif
  if speed eq 0d0 then begin
    if ~keyword_set(skip_missing_wind) then message, 'VGSE must be nonzero.'
    tilt = !values.d_nan
    return
  endif

  year = long(year_in)
  doy = long(doy_in)
  ; CDF year zero is 1 BCE (civil year -1 in GREG2JUL).
  civil_year = year - (year eq 0L)
  day_fraction = (3600d0*hour + 60d0*minute + second)/86400d0
  if ~finite(day_fraction) then message, 'Time components must be finite.'
  if (day_fraction lt 0d0) || (day_fraction ge 1d0) then begin
    ; Carry whole days into the date once, so that the IGRF coefficients and
    ; the Sun use the same day (GEOPACK passes the unnormalized day of year to
    ; IGRF and the unnormalized time to SUN).
    if abs(day_fraction) gt 3660000d0 then message, 'Time is outside the years 0-9999.'
    whole_days = floor(day_fraction)
    day_fraction -= whole_days
    ; Julian day number of the normalized date. Find its year with GREG2JUL
    ; (CDF year Y is civil year Y-1 for Y <= 0).
    julian = greg2jul(1, 1, civil_year) + doy - 1L + long(whole_days)
    year = year + long(floor((julian - greg2jul(1, 1, civil_year))/365.2425d0))
    while greg2jul(1, 1, year - (year le 0L)) gt julian do year--
    while greg2jul(1, 1, year + 1L - (year + 1L le 0L)) le julian do year++
    civil_year = year - (year le 0L)
    doy = julian - greg2jul(1, 1, civil_year) + 1L
    if (year lt 0L) || (year gt 9999L) then message, 'Time is outside the years 0-9999.'
  endif

  spd_geopack_igrf_coeff, year, doy, g, h, quiet=quiet, reported=reported
  pole = -[g[1, 1], h[1, 1], g[1, 0]]
  moment = sqrt(total(pole*pole, /double))
  pole /= moment

  ; SUN_08 specifies 1901-2099. Outside that interval evaluate its
  ; approximation at the requested date and report the extrapolation once.
  if (year lt 1901L || year gt 2099L) && ~keyword_set(quiet) && n_elements(extrapolation_reported) eq 0 then begin
    message, 'Solar position and sidereal time are extrapolated outside 1901-2099.', /informational
    extrapolation_reported = 1b
  endif
  days = greg2jul(1, 1, civil_year) - greg2jul(12, 31, 1899) + doy - 1.5d0 + day_fraction
  rad = 1d0/57.295779513d0
  centuries = days/36525d0
  mean_longitude = (279.696678d0 + 0.9856473354d0*days) mod 360d0
  anomaly = ((358.475845d0 + 0.985600267d0*days) mod 360d0)*rad
  longitude = rad*(mean_longitude + (1.91946d0 - 0.004789d0*centuries)*sin(anomaly) + $
    0.020094d0*sin(2d0*anomaly)) - 9.924d-5
  obliquity = (23.45229d0 - 0.0130125d0*centuries)*rad
  gst = ((279.690983d0 + 0.9856473354d0*days + 360d0*day_fraction + 180d0) mod 360d0)*rad

  ; GEOPACK SUN uses 3.141592654 for pi in the right ascension; rotate by the
  ; difference to reproduce it (about 4e-10 rad).
  offset = 3.141592654d0 - !dpi
  u = cos(longitude)
  v = cos(obliquity)*sin(longitude)
  sun = [u*cos(offset)-v*sin(offset), u*sin(offset)+v*cos(offset), sin(obliquity)*sin(longitude)]
  ecliptic_north = [0d0, -sin(obliquity), cos(obliquity)]
  ecliptic_east = crossp(ecliptic_north, sun)

  spin = [0d0, 0d0, 1d0]
  geo = reform([cos(gst), sin(gst), 0d0, -sin(gst), cos(gst), 0d0, spin], 3, 3)
  dip = reform(geo # pole, 3)
  mag_east = crossp(spin, dip)
  mag_east /= sqrt(total(mag_east*mag_east, /double))
  gsm_y = crossp(dip, sun)
  gsm_y /= sqrt(total(gsm_y*gsm_y, /double))
  gse = reform([sun, ecliptic_east, ecliptic_north], 3, 3)
  gsw_x = sun
  gsw_y = gsm_y
  gsw_valid = 1b
  if keyword_set(v08) then begin
    gsw_x = reform(gse # (-wind/speed), 3)
    gsw_y = crossp(dip, gsw_x)
    ; For unit axes this is sin(angle)^2. Near parallel or antiparallel
    ; alignment, normalizing the cross product amplifies roundoff.
    transverse2 = total(gsw_y*gsw_y, /double)
    if transverse2 le (machar(/double)).eps then begin
      if ~keyword_set(optional_gsw) then begin
        if ~keyword_set(skip_missing_wind) then message, 'VGSE is aligned with the magnetic axis; GSW is undefined.'
        tilt = !values.d_nan
        return
      endif
      gsw_valid = 0b
      gsw_x = replicate(!values.d_nan, 3)
      gsw_y = gsw_x
    endif else gsw_y /= sqrt(transverse2)
  endif

  ; Legacy SM uses the Earth-Sun line. The 2008 family uses the wind axis.
  sm_y = keyword_set(v08) ? gsw_y : gsm_y
  tilt_axis = keyword_set(v08) ? gsw_x : sun
  ps = gsw_valid ? asin((total(dip*tilt_axis, /double) > (-1d0)) < 1d0) : !values.d_nan
  frames = dblarr(3, 3, 7)
  frames[*, *, 0] = geo
  frames[*, *, 1] = reform([crossp(mag_east, dip), mag_east, dip], 3, 3)
  frames[*, *, 2] = identity(3, /double)
  frames[*, *, 3] = reform([crossp(sm_y, dip), sm_y, dip], 3, 3)
  frames[*, *, 4] = reform([sun, gsm_y, crossp(sun, gsm_y)], 3, 3)
  frames[*, *, 5] = gse
  frames[*, *, 6] = reform([gsw_x, gsw_y, crossp(gsw_x, gsw_y)], 3, 3)
  if ~gsw_valid then begin
    frames[*, *, 3] = !values.d_nan
    frames[*, *, 6] = !values.d_nan
  endif
  state = {tilt:ps, moment:moment, frames:frames, g:g, h:h, $
    year:long(year), doy:long(doy), vgse:wind, gsw_valid:gsw_valid}
  saved = spd_geopack_state(v08 = v08, set = state)
  tilt = ps*180d0/!dpi
end
