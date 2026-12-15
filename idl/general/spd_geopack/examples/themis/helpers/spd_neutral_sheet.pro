; ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;
; spd_neutral_sheet - This routine calculates the NS position along the zaxis
; at a specific x and y location, Z of the NS in gsm coordinates.
; The value is positive if the NS is above Z=0 gsm plane, negative if below
; All input,output in re.
; Models include 'sm','themis', 'aen', 'den', 'fairfield',
; 'den-fairfield', 'lopez'. Default is 'themis'.
;
; *** WARNING *** These models have been initially verified but require
; more testing. Use with caution!!!
;
; ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;
; Inputs:
;
; time - array of time stamps for position data. Time is double precision
; number of seconds since Jan 01, 1970.
; gsm_pos - position data, units are in RE, default coordinate system is gsm
; pos=[x,y,z] (ex: x=pos[*,0], y=pos[*,1], z=pos[*,2]) an Nx3 array
;
; Input Keywords [optional]:
;
; model - name of the neutral sheet model used to generate distance data
; Models include 'sm','themis', 'aen', 'den', 'fairfield', 'den-fairfield',
; 'lopez'. Default is 'themis'.
; kp - kp value used by the lopez model. Default value is 0.
; mlt - magnetic latitude in degrees used by the lopez model. Default is 0.0
; in_coord - set this keyword equal to the input coordinate system of the data
; if it's not in gsm coordiantes. Valid coordinate systems are:
; [gei, gsm, sm, gse, geo]
; sc2NS - if set, the routine returns distance to the neutral sheet from the spacecraft
; position
;
; Output Keywords:
;
; distance2NS - Z of the NS in gsm coordinates. The value is positive if the NS is above Z=0 gsm plane,
; negative if below
; If /sc2NS is set the value is positive if the NS is northward of the SC location,
; and negative if below
;
; Example:
; spd_neutral_sheet, time, gsm_pos, model='themis', distance2NS=distance2NS
; spd_neutral_sheet, time, gsm_pos, model='lopez', kp=kp, mlt=mlt
; spd_neutral_sheet, time, gsm_ops, model='sm', /sc2NS
;
;
; Notes:
; 1. The THM model returns the closest results at larger distances and
; the LM model - for smaller distances.
; 2. While the model scripts work, there is no such thing as the best
; or most accurate model.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/examples/themis/helpers/spd_neutral_sheet.pro $
;
; ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
;NAME:
; spd_sm_ns_model
;
;PURPOSE:
; This routine calculates the NS position along the zaxis at a specific x and y location.
;
;CALLING SEQUENCE:
; zNS=spd_sm_ns_model(time, position)
; or
; dz2NS=spd_sm_ns_model(time, position, /sc2ns)
;
;INPUT:
; time - string or double format
;        double(s)  seconds since 1970
;        string(s)  format:  YYYY-MM-DD/hh:mm:ss
; gsm_pos - position vector in GSM coordinates in re (pos[*,3])
;
;OUTPUT: returns Z displacement of the neutral sheet above or below the XY plane in Re (zgsm of the NS)
;        Value is positive if NS is above z=0 gsm plane, negative if below
;
;KEYWORDS
;    sc2NS - if set returns Z displacement from the spacecraft to the neutral sheet
;            Value is positive if the NS is northward of the SC location, and negative if below
;
;
;NOTES:
;    For the nominal mission, THEMIS used this model for the inner probes
;
;HISTORY:
;
;-----------------------------------------------------------------------------

function spd_sm_ns_model, time, gsm_pos, sc2ns = sc2NS
  compile_opt idl2

  ; convert gsm to sm coordinates
  cotrans, gsm_pos, sm_pos, time, /gsm2sm
  zns = gsm_pos[*, 2] - sm_pos[*, 2]

  if undefined(sc2NS) then begin
    RETURN, zns
  endif else begin
    sc2NS = gsm_pos[*, 2] - zns
    RETURN, sc2NS
  endelse
end

;++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
;NAME:
; spd_themis_NS_model
;
;PURPOSE:
; This routine calculates the position along the zaxis at a specific
; x and y location. The themis model is used for this calculation.
; The themis model uses z-sm (converted from z-gsm) for the inner probes
; and the Hammond model for the outer probes.
;
;INPUT:
; time - string or double format
;        double(s)  seconds since 1970
;        string(s)  format:  YYYY-MM-DD/hh:mm:ss
; gsm_pos - position vector in GSM coordinates in re (pos[*,3])
;
;OUTPUT: returns Z displacement of the neutral sheet above or below the XY plane in Re (zgsm of the NS)
;        Value is positive if NS is above z=0 gsm plane, negative if below
;
;KEYWORDS
;    sc2NS - if set returns Z displacement from the spacecraft to the neutral sheet
;            Value is positive if the NS is northward of the SC location, and negative if below
;
;NOTES;
; Reference:
; The themis model uses z-sm (converted from z-gsm) for the inner probes
; and the Hammond model (default) for the outer probes. The algorithm can be found
; in ssllib neutralsheet.pro.
;
;HISTORY:
;
;-----------------------------------------------------------------------------

function spd_themis_ns_model, time, gsm_pos, sc2ns = sc2NS
  compile_opt idl2

  ; initialize constants and variables
  re = 6378.
  h0 = 8.6 ; 10.5        ; hinge point of the neutral sheet
  rad = !pi / 180.
  dz2NS = make_array(n_elements(time), /double)
  tilt = make_array(n_elements(time), /double)

  ; constants used in hammond model
  H1 = 8.6
  Y0 = 20.2
  D = 12.2

  ; calculate the radial distance
  rdist = sqrt(gsm_pos[*, 0] ^ 2 + gsm_pos[*, 1] ^ 2 + gsm_pos[*, 2] ^ 2)

  ; Use the sm coordinates for radial distances <= h0  (8.6)
  sm_ind = where(rdist le h0, ncnt)
  if ncnt gt 0 then begin
    cotrans, gsm_pos[sm_ind, *], sm_pos, time[sm_ind], /gsm2sm
    dz2NS[sm_ind] = -sm_pos[*, 2]
  endif

  ; Use the Hammond model for radial distances > h0  (8.6)
  lr_ind = where(rdist gt h0, ncnt)
  if ncnt gt 0 then begin
    ; initialize variables
    x = gsm_pos[lr_ind, 0]
    y = gsm_pos[lr_ind, 1]
    z = gsm_pos[lr_ind, 2]
    tilt = make_array(n_elements(x), /double)
    ; check input time format and convert to doy, hr, min
    for i = 0, n_elements(x) - 1 do begin
      if size(time, /type) eq 5 or size(time, /type) eq 7 then begin
        time_struc = time_struct(time[lr_ind[i]])
        yr = time_struc.year
        doy = time_struc.doy
        hr = time_struc.hour
        mm = time_struc.min
        sc = time_struc.sec
      endif else begin
        print, 'Invalid time format. Format: YYYY-MM-DD/hh:mm:ss or seconds since 1970'
        RETURN, -1
      endelse
      ; calculate the tilt in degrees
      spd_geopack_recalc, yr, doy, hr, mm, sc, tilt = tt
      tilt[i] = tt * rad ; convert to radians
    endfor
    ; hammond model
    iless = where(abs(y) lt Y0, jless)
    if (jless gt 0) then dz2NS[lr_ind[iless]] = ((H1 + D) * sqrt(1 - y[iless] ^ 2 / Y0 ^ 2) - D) * sin(tilt[iless])
    imore = where(abs(y) ge Y0, jmore)
    if (jmore gt 0) then dz2NS[lr_ind[imore]] = -D * sin(tilt[imore])
  endif

  if undefined(sc2NS) then begin
    RETURN, gsm_pos[*, 2] - (-dz2NS)
  endif else begin
    RETURN, -dz2NS
  endelse
end

;+++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
;NAME:
; spd_aen_ns_model
;
;PURPOSE:  This program is to find the AEN(Analytical Equatorial Neutral) sheet in the
;          magnetopause in different time and position
;
;INPUT:
; time - string or double format
;        double(s)  seconds since 1970
;        string(s)  format:  YYYY-MM-DD/hh:mm:ss
; gsm_pos - position vector in GSM coordinates in re (pos[*,3])
;
;OUTPUT: returns Z displacement of the neutral sheet above or below the XY plane in Re (zgsm of the NS)
;        Value is positive if NS is above z=0 gsm plane, negative if below
;
;KEYWORDS
;    sc2NS - if set returns Z displacement from the spacecraft to the neutral sheet
;            Value is positive if the NS is northward of the SC location, and negative if below
;
;NOTES:
;
; References:
;(1) AEN(Analytical Equatorial Neutral):
;    Zhu, M. and R.-L. Xu, 1994, A continuous neutral sheet model and a normal
;    curved coordinate system in the magnetotail,  Chinese J. Space Science,  14,
;    (4)269, (in Chinese).
;    Wang, Z.-D. and R.-L. Xu, Neutral Sheet Observed on ISEE Satellite,
;    Geophysical Research Letter, 21, (19)2087, 1994.
;(2) Magnetopause model:
;    Sibeck, D. G., R. E. Lopez, and E. C. Roelof, Solar wind control of the
;    magnetopause shape, location, and motion, J. Grophys. Res., 96, 5489, 1991
;
;HISTORY:
;
;-----------------------------------------------------------------------------

function spd_aen_ns_model, time, gsm_pos, z2ns = z2ns, sc2ns = sc2NS
  compile_opt idl2

  ; initialize constants
  rad = !pi / 180.
  h0 = 12.6 / !pi

  dz2ns = make_array(n_elements(time), /double)

  for i = 0, n_elements(time) - 1 do begin
    ; convert time into year, doy, ....
    if size(time, /type) eq 5 or size(time, /type) eq 7 then begin
      time_struc = time_struct(time[i])
      yr = time_struc.year
      doy = time_struc.doy
      hr = time_struc.hour
      mm = time_struc.min
      sc = time_struc.sec
    endif else begin
      print, 'Invalid time format. Format: YYYY-MM-DD/hh:mm:ss or seconds since 1970'
      RETURN, -1
    endelse

    ; calculate the tilt angle
    spd_geopack_recalc, yr, doy, hr, mm, sc, tilt = tt

    ; calcuate the position of the neutral sheet
    dz2ns[i] = -h0 * sin(tt * rad) * atan(gsm_pos[i, 0] / 5) * (2 * cos(gsm_pos[i, 1] / 6))
  endfor

  if undefined(sc2NS) then begin
    RETURN, dz2ns
  endif else begin
    RETURN, gsm_pos[*, 2] - dz2ns
  endelse
end

;++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
;NAME:
; spd_den_ns_model
;
;PURPOSE:
; This program finds the DEN(Displaced Equatorial Neutral) sheet inside
;  the magnetopause in different tine and positions. The routine calculates
;  the position along the zaxis at a specific location.
;
;INPUT:
; time - string or double format
;        double(s)  seconds since 1970
;        string(s)  format:  YYYY-MM-DD/hh:mm:ss
; gsm_pos - position vector in GSM coordinates in re (pos[*,3])
;
;OUTPUT: returns Z displacement of the neutral sheet above or below the XY plane in Re (zgsm of the NS)
;        Value is positive if NS is above z=0 gsm plane, negative if below
;
;KEYWORDS
;    sc2NS - if set returns Z displacement from the spacecraft to the neutral sheet
;            Value is positive if the NS is northward of the SC location, and negative if below
;
;NOTES:
;References:
;(1) DEN(Displaced Equatorial Neutral):
;    Xu, R.-L., A Displaced Equatorial Neutral Sheet Surface Observed on ISEE-2
;    Satellite,  J. Atmospheric and Terrestrial Phys., 58, 1085, 1991
;(2) Magnetopause model:
;    Sibeck, D. G., R. E. Lopez, and R. C. Roelof, Solar wind control of the
;    magnetopause shape, location, and motion, J. Grophys. Res., 96, 5489, 1991
;Original Authors of the FORTRAN source code:
;Ronglan XU and Lei LI, Center for Space Sci. and Applied Res.,
;Chinese Academy of Sciences, PO Box 8701, Beijing 100080, China
;E-mail: XURL@SUN.IHEP.AC.CN, XURL@SUN20.CSSAR.AC.CN
;
;This source code was ported from the original FORTRAN source code into IDL
;The original source code only calculated to 10.05 RE. In this IDL version
;that restriction was increased to 25.
;
;HISTORY:
;
;-----------------------------------------------------------------------------

; helper function
pro spd_SMPF, xgsm, rmp, im
  compile_opt idl2

  im = 0
  rmp2 = -0.14 * xgsm ^ 2 - 18.2 * xgsm + 217.4
  if rmp2 lt 0 then begin
    im = 9999.99
  endif else begin
    rmp = sqrt(rmp2)
    if xgsm le -65 then rmp = 28.5
  endelse
end

; helper function
pro spd_SFA4, aa, bb, cc, dd, x
  compile_opt idl2

  ndx = 0
  xmin = 0
  xmax = 50
  ndxmax = 3
  dx = 1
  x = xmin
  yy = x ^ 4 + aa * x ^ 3 + bb * x ^ 2 + cc * x + dd

  while ndx le ndxmax do begin
    x = x + dx
    if x ge xmax then begin
      ndx = 0
      RETURN
    endif
    y = x ^ 4 + aa * x ^ 3 + bb * x ^ 2 + cc * x + dd
    ry = y / yy
    if ry lt 0. then begin
      x = x - dx
      dx = dx / 10.
      ndx = ndx + 1
    endif else begin
      yy = y
    endelse
  endwhile
end

; helper function
pro spd_SD1, til, H, H1, xgsm, d
  compile_opt idl2

  ct = cos(til)
  xx = xgsm
  xh = -H * ct
  if xgsm ge xh then xx = xh

  ; calculate the radius of the cross section
  if xx le -5. then rm = 9 * (10 - 3 * xx) / (10 - xx) + 3
  if xx gt -5. then rm = sqrt(18 ^ 2 - (xx + 5) ^ 2)
  rm2 = rm ^ 2

  ; in cross_section areas above and below the neutral
  ; sheet
  aa = 4 * H - (32 * rm2 * H ^ 2) / (!pi ^ 2 * H1 ^ 2 * (H - xx / ct))
  bb = 2 * H ^ 2 * (3. - 8. * rm2 / (!pi ^ 2 * H1 ^ 2))
  cc = 4 * (H ^ 3)
  dd = H ^ 4
  spd_SFA4, aa, bb, cc, dd, x

  d = x
  if xgsm ge xh then begin
    fk = -x / sqrt(-xh)
    d = -fk * sqrt(-xgsm)
  endif
end

function spd_den_ns_model, time, gsm_pos, sc2ns = sc2NS
  compile_opt idl2

  ; calcuate the position of the neutral sheet along z axis
  H = 25.5
  H1 = 25.05
  rad = !pi / 180.

  dz2ns = make_array(n_elements(time), /float)

  for i = 0, n_elements(time) - 1 do begin
    done = 0
    xgsm = gsm_pos[i, 0]
    ygsm = gsm_pos[i, 1]

    if size(time, /type) eq 5 or size(time, /type) eq 7 then begin
      time_struc = time_struct(time[i])
      yr = time_struc.year
      doy = time_struc.doy
      hr = time_struc.hour
      mm = time_struc.min
      sc = time_struc.sec
    endif else begin
      print, 'Invalid time format. Format: YYYY-MM-DD/hh:mm:ss or seconds since 1970'
      RETURN, -1
    endelse

    ; get tilt angle of magnetic pole
    spd_geopack_recalc, yr, doy, hr, mm, sc, tilt = tt
    tilt = tt * rad

    if xgsm gt -100. then begin
      spd_SD1, tilt, H, H1, xgsm, d
      ym21 = ((H1 * (H + d)) ^ 2) * (1 - (xgsm / (H * cos(tilt))) ^ 2)
      ym22 = (H + d) ^ 2 - (d - xgsm / cos(tilt)) ^ 2
      ym2 = ym21 / ym22
      if ym2 lt 0 then begin
        ie[i] = 2
        continue
      endif
      ym = sqrt(ym2)
      xd2 = ((H * cos(tilt)) ^ 2) * (1 - (ygsm / H1) ^ 2)
      if abs(ygsm) gt H1 then xd2 = 0
      ; find the equatorial region
      xd = sqrt(xd2)
      rd = sqrt(xd ^ 2 + ygsm ^ 2)
      rsm = sqrt(xgsm ^ 2 + ygsm ^ 2)
      if xgsm gt 0 or rsm le rd then begin
        dz2ns[i] = -xgsm * sin(tilt) / cos(tilt)
        done = 1
      endif
      if abs(ygsm) gt ym && done ne 1 then begin
        dz2ns[i] = -d * sin(tilt)
        done = 1
      endif
      if done ne 1 then begin
        dz2ns[i] = ((H + d) * sqrt(1 - (ygsm ^ 2) / ym2) - d) * sin(tilt)
      endif
    endif ; end of xgsm LE 0.
  endfor

  if undefined(sc2NS) then begin
    RETURN, dz2ns
  endif else begin
    sc2NS = gsm_pos[*, 2] - dz2ns
    RETURN, sc2NS
  endelse
end

;++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
;NAME:
; spd_fairfield_NS_model
;
;PURPOSE:
; This routine calculates the position along the zaxis at a specific
; x and y location. The Fairfield model is used to this calculation.
;
;INPUT:
; time - string or double format
;        double(s)  seconds since 1970
;        string(s)  format:  YYYY-MM-DD/hh:mm:ss
; gsm_pos - position vector in GSM coordinates in re (pos[*,3])
;
;OUTPUT: returns Z displacement of the neutral sheet above or below the XY plane in Re (zgsm of the NS)
;        Value is positive if NS is above z=0 gsm plane, negative if below
;
;KEYWORDS
;    sc2NS - if set returns Z displacement from the spacecraft to the neutral sheet
;            Value is positive if the NS is northward of the SC location, and negative if below
;
;NOTES:
;Reference:
; A statistical determination of the shape and position of the
; geomagnetic neutral sheet,  Journal of Geophysical Research,
; Vol. 85, No A2, pages 775-780, February 1, 1980
; Author - D. Fairfield
;
;HISTORY:
;
;-----------------------------------------------------------------------------

function spd_fairfield_ns_model, time, gsm_pos, sc2ns = sc2NS
  compile_opt idl2

  ; constants (in re)
  h0 = 10.5
  y0 = 22.5
  d = 14.

  rad = !pi / 180.
  dz2NS = make_array(n_elements(time), /double)
  tilt = make_array(n_elements(time), /double)

  for i = 0, n_elements(time) - 1 do begin
    ; check input time format and convert to doy, hr, min
    if size(time, /type) eq 5 or size(time, /type) eq 7 then begin
      time_struc = time_struct(time[i])
      yr = time_struc.year
      doy = time_struc.doy
      hr = time_struc.hour
      mm = time_struc.min
      sc = time_struc.sec
    endif else begin
      print, 'Invalid time format. Format: YYYY-MM-DD/hh:mm:ss or seconds since 1970'
      RETURN, -1
    endelse

    ; calculate tilt angle of geomagnetic axis
    spd_geopack_recalc, yr, doy, hr, mm, sc, tilt = tt
    tilt[i] = tt * rad
  endfor

  ; calcuate the position of the neutral sheet along z axis
  y_ge_y0 = where(abs(gsm_pos[*, 1]) ge y0, ge_count)
  y_lt_y0 = where(abs(gsm_pos[*, 1]) lt y0, lt_count)
  if (ge_count gt 0) then begin
    dz2NS[y_ge_y0] = -d * sin(tilt[y_ge_y0])
  endif
  if (lt_count gt 0) then begin
    dz2NS[y_lt_y0] = ((h0 + d) * sqrt(1 - gsm_pos[y_lt_y0, 1] ^ 2 / y0 ^ 2) - d) * sin(tilt[y_lt_y0])
  endif

  if undefined(sc2NS) then begin
    RETURN, dz2NS
  endif else begin
    sc2NS = gsm_pos[*, 2] - dz2NS
    RETURN, sc2NS
  endelse
end

;+
;NAME:
; spd_den_fairfield_ns_model
;
;PURPOSE:
; This routine calculates the position along the zaxis at a specific
; x and y location.
;
;INPUT:
; time - string or double format
;        double(s)  seconds since 1970
;        string(s)  format:  YYYY-MM-DD/hh:mm:ss
; gsm_pos - position vector in GSM coordinates in re (pos[*,3])
;
;OUTPUT: returns Z displacement of the neutral sheet above or below the XY plane in Re (zgsm of the NS)
;        Value is positive if NS is above z=0 gsm plane, negative if below
;
;KEYWORDS
;    sc2NS - if set returns Z displacement from the spacecraft to the neutral sheet
;            Value is positive if the NS is northward of the SC location, and negative if below
;
;
;HISTORY:
;
;-----------------------------------------------------------------------------

function spd_den_fairfield_ns_model, time, gsm_pos, sc2ns = sc2NS
  compile_opt idl2

  ; initialize constants
  rad = !pi / 180.
  dz2ns = make_array(n_elements(time), /double)

  ; Use the den model for radial distances <12.re
  rdist = sqrt(gsm_pos[*, 0] ^ 2 + gsm_pos[*, 1] ^ 2 + gsm_pos[*, 2] ^ 2)
  sm_ind = where(rdist le 10., ncnt)
  if ncnt gt 0 then dz2ns[sm_ind] = (spd_den_ns_model(time[sm_ind], gsm_pos[sm_ind, *]))

  ; use the fairfield model for radial distances >12.re
  lr_ind = where(rdist gt 10., ncnt)
  if ncnt gt 0 then dz2ns[lr_ind] = (spd_fairfield_ns_model(time[lr_ind], gsm_pos[lr_ind, *]))

  if undefined(sc2NS) then begin
    RETURN, dz2ns
  endif else begin
    sc2NS = gsm_pos[*, 2] - dz2ns
    RETURN, sc2NS
  endelse
end

;++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
;NAME:
; spd_lopez_NS_model
;
;PURPOSE:
; This routine calculates the position along the zaxis at a specific
; x and y location. The Lopez model is used for this calculation.
;
;INPUT:
; time - string or double format
;        double(s)  seconds since 1970
;        string(s)  format:  YYYY-MM-DD/hh:mm:ss
; gsm_pos - position vector in GSM coordinates in re (pos[*,3])
; kp - kp index value
; mlt - magnetic local time in degrees (0=midnight)
;
;OUTPUT: returns Z displacement of the neutral sheet above or below the XY plane in Re (zgsm of the NS)
;        Value is positive if NS is above z=0 gsm plane, negative if below
;
;KEYWORDS
;    sc2NS - if set returns Z displacement from the spacecraft to the neutral sheet
;            Value is positive if the NS is northward of the SC location, and negative if below
;
;NOTES:
;Reference:
; The position of the magnetotail neutral sheet in the near-Earth Region,
; Geophysical Research Letters, Vol. 17, No 10, pages 1617-1620, 1990
; Author - Ramon E. Lopez
;
; The lopez model is best used for distances <8.8 RE
;
;HISTORY:
;
;-----------------------------------------------------------------------------

function spd_lopez_ns_model, time, gsm_pos, kp = kp, mlt = mlt, sc2ns = sc2NS
  compile_opt idl2

  ; constants
  re = 6378.
  rad = !pi / 180.
  if ~keyword_set(kp) then kp = 0
  if ~keyword_set(mlt) then mlt = 0.0
  tilt = make_array(n_elements(time), /double)
  tt = make_array(n_elements(time), /double)

  for i = 0, n_elements(time) - 1 do begin
    ; check input time format and convert to doy, hr, min
    if size(time, /type) eq 5 or size(time, /type) eq 7 then begin
      time_struc = time_struct(time[i])
      yr = time_struc.year
      doy = time_struc.doy
      hr = time_struc.hour
      mm = time_struc.min
      sc = time_struc.sec
    endif else begin
      print, 'Invalid time format. Format: YYYY-MM-DD/hh:mm:ss or seconds since 1970'
      RETURN, -1
    endelse

    ; calculate tilt angle of geomagnetic axis
    spd_geopack_recalc, yr, doy, hr, mm, sc, tilt = t
    tt[i] = t
    tilt[i] = tt[i]
  endfor

  ; calcuate the position of the neutral sheet along z axis
  rdist = sqrt(gsm_pos[*, 0] ^ 2 + gsm_pos[*, 1] ^ 2 + gsm_pos[*, 2] ^ 2)
  mlat = -(0.14 * kp + 0.69) * ((cos(rad * mlt)) ^ .3333333) * (0.065 * (rdist ^ 0.8) - 0.16) * tilt
  mlat = mlat + tilt

  ; convert magnetic latitude to position
  spd_rthph2xyz, rdist, mlat, mlt, x, y, z
  dz2NS = z

  if undefined(sc2NS) then begin
    RETURN, dz2NS
  endif else begin
    sc2NS = gsm_pos[*, 2] - dz2NS
    RETURN, sc2NS
  endelse
end

; Helper function for the lopez model
; converts spherical to cartesian coordinates
; NOTE: th,ph in degrees, and th is latitude (not colatitude) (i.e. [-90->90])
pro spd_rthph2xyz, r, th, ph, x, y, z
  compile_opt idl2

  FLAG = 6.8792e+28
  FLAG98 = 0.98 * FLAG
  PI = 3.1415926535898

  thrad = th * PI / 180.
  phrad = ph * PI / 180.
  sth = sin(thrad)
  cth = cos(thrad)
  sph = sin(phrad)
  cph = cos(phrad)
  x = r * cth * cph
  y = r * cth * sph
  z = r * sth

  iflags = where((r gt FLAG98) or (th gt FLAG98) or (ph gt FLAG98), iany)
  if (iany gt 0) then begin
    x[iflags] = FLAG
    y[iflags] = FLAG
    z[iflags] = FLAG
  endif

  RETURN
end

; C
; C  INPUT:   XGSM,YGSM,ZGSM: position of a point inside the magnetosphere
; C           PSI:  geodipole tilt angle in radians
; C           PDYN: solar wind ram pressure in nanoPascals
; c           ByIMF, BzIMF:  Y- and Z- GSM components of the IMF in nT
; c                            (averaged over previous 30 minutes)
; C
; c  OUTPUT:  XGSM_S,YGSM_S,ZGSM_S: GSM coordinates of a point of the TAG14 equatorial sheet,
; c           located at the same geocentric distance R=sqrt(XGSM^2+YGSM^2+ZGSM^2)
; c           and lying in the same GSM meridian plane as the original point {XGSM,YGSM,ZGSM}
; c
; c  Author: N. A. Tsyganenko, Dec.18, 2014
; c  Reference:  Tsyganenko, N. A., V. A. Andreeva, and E. I. Gordeev, Internally and externally induced deformations
; c              of the magnetospheric equatorial current as inferred from spacecraft data,
; c              Ann.Geophys., v.33, pp.1-11, doi:10.5194/angeo-33-1-2015, 2015.
; c
;
; Translated from FORTRAN by Chat-GPT4
; Original FORTRAN source code:
; https://geo.phys.spbu.ru/~tsyganenko/models/cs/TAG14.for
;
;

pro spd_TAG14_EQUAT_SHEET, XGSM, YGSM, ZGSM, PSI, PDYN, ByIMF, BzIMF, XGSM_S, YGSM_S, ZGSM_S
  compile_opt idl2

  PI = !dpi
  ERR = 1.d-8

  ; Constants
  RH0 = 11.01595255d0
  RH1 = 6.054799445d0
  RH2 = 0.8376136340d0
  RH3 = -2.283371357d0
  RH4 = -0.2505011095d0
  RH5 = -0.9648465280d0
  T0 = 0.2865647076d0
  T1 = 0.1847283161d0
  A00 = 2.909423481d0
  A01 = -0.1585372900d0
  A02 = 0.5648121327d0
  A10 = 1.889466989d0
  A11 = 0.6086006001d-01
  A12 = 0.4853873874d0
  ALPHA0 = 7.128509839d0
  DALPHA1 = 4.867577218d0
  DALPHA2 = -0.2248219212d0
  DALPHA3 = -0.1441988549d0
  XAPPA = -0.2868279445d0
  BETA0 = 2.179888855d0
  BETA1 = 0.4035940369d0

  XGSM1 = XGSM
  YGSM1 = YGSM
  ZGSM1 = ZGSM
  R = sqrt(XGSM1 ^ 2 + YGSM1 ^ 2 + ZGSM1 ^ 2)
  THETA = acos(ZGSM1 / R)

  if (XGSM1 eq 0.d0 and YGSM1 eq 0.d0) then begin
    PHI = 0.d0
  endif else begin
    PHI = atan(YGSM1, XGSM1)
  endelse

  BYFACT = ByIMF / 5.d0
  BZFACT = BzIMF / 5.d0

  PDYN_0 = 2.d0
  PFACT = (PDYN / PDYN_0) ^ XAPPA - 1.d0

  CPS = cos(PSI)
  SPS = sin(PSI)
  CP = cos(PHI)
  SP = sin(PHI)
  TH1 = 0.d0
  TH2 = PI

  while abs(TH1 - TH2) gt ERR do begin
    TH = 0.5d0 * (TH1 + TH2)

    XGSM1 = R * sin(TH) * CP
    YGSM1 = R * sin(TH) * SP
    ZGSM1 = R * cos(TH)
    XSM = XGSM1 * CPS - ZGSM1 * SPS
    YSM = YGSM1
    ZSM = XGSM1 * SPS + ZGSM1 * CPS

    RHO = sqrt(XSM ^ 2 + YSM ^ 2)

    if (abs(RHO) lt 1.d-6) then begin
      COSPHI = 1.d0
      SINPHI = 0.d0
    endif else begin
      COSPHI = XSM / RHO
      SINPHI = YSM / RHO
    endelse

    ALPHA = ALPHA0 + DALPHA1 * COSPHI + DALPHA2 * PFACT + DALPHA3 * BZFACT
    BETA = BETA0 + BETA1 * BZFACT

    RH = RH0 + RH1 * PFACT + RH2 * BZFACT + (RH3 + RH4 * PFACT + RH5 * BZFACT) * COSPHI
    T = T0 + T1 * PFACT
    A0 = A00 + A01 * PFACT + A02 * BZFACT
    A1 = A10 + A11 * PFACT + A12 * BZFACT

    F = 1.d0 - (1.d0 + (RHO / RH) ^ ALPHA) ^ (1.d0 / ALPHA)
    G = A0 + A1 * COSPHI
    F1 = T * BYFACT * (RHO / 10.d0) ^ BETA * SINPHI

    ZSM_SHEET = RH * tan(PSI) * F * G + F1

    FF = ZSM - ZSM_SHEET

    if (FF gt 0.d0) then begin
      TH1 = TH
    endif else begin
      TH2 = TH
    endelse
  endwhile

  THETA_S_GSM = 0.5d0 * (TH1 + TH2)

  XGSM_S = R * sin(THETA_S_GSM) * CP
  YGSM_S = R * sin(THETA_S_GSM) * SP
  ZGSM_S = R * cos(THETA_S_GSM)

  RETURN
end

pro spd_neutral_sheet, time, pos, kp = kp, model = model, mlt = mlt, in_coord = incoord, $
  distance2ns = distance2NS, sc2ns = sc2NS
  compile_opt idl2

  ; validate and initialize parameters if not set
  if ~keyword_set(model) then model = 'themis' else model = strlowcase(model)
  models = ['sm', 'themis', 'aen', 'den', 'fairfield', 'den_fairfield', 'lopez']
  res = where(model eq models, ncnt)
  if ncnt le 0 then begin
    print, 'An invalid neutral sheet model name was used. Valid entries include: '
    print, models
    RETURN
  endif

  ; check input coordinate system, convert to gsm if needed
  if ~keyword_set(in_coord) then in_coord = 'gsm' else in_coord = strlowcase(in_coord)
  case in_coord of
    'gsm': gsm_pos = pos
    'sm': cotrans, pos, gsm_pos, time, /sm2gsm
    'gei': begin
      cotrans, pos, gse_pos, time, /gei2gse
      cotrans, gse_pos, gsm_pos, time, /gse2gsm
    end
    'gse': cotrans, pos, gsm_pos, time, /gse2gsm
    'geo': begin
      cotrans, pos, gei_pos, time, /geo2gei
      cotrans, gei_pos, gse_pos, time, /gei2gse
      cotrans, gse_pos, gsm_pos, time, /gse2gsm
    end
    else: begin
      print, 'Invalid coordinate system.'
      print, 'Valid coordinate systems are: [gei, gsm, sm, gse, geo]'
      RETURN
    endelse
  endcase

  ; call the appropriate neutral sheet model
  case model of
    'sm': distance2NS = spd_sm_ns_model(time, gsm_pos, sc2ns = sc2NS)
    'themis': distance2NS = spd_themis_ns_model(time, gsm_pos, sc2ns = sc2NS)
    'aen': distance2NS = spd_aen_ns_model(time, gsm_pos, sc2ns = sc2NS)
    'den': distance2NS = spd_den_ns_model(time, gsm_pos, sc2ns = sc2NS)
    'fairfield': distance2NS = spd_fairfield_ns_model(time, gsm_pos, sc2ns = sc2NS)
    'den_fairfield': distance2NS = spd_den_fairfield_ns_model(time, gsm_pos, sc2ns = sc2NS)
    'lopez': distance2NS = spd_lopez_ns_model(time, gsm_pos, kp = kp, mlt = mlt, sc2ns = sc2NS)
    else: begin
      print, 'Invalid neutral sheet model.'
      print, 'Valid models are: [sm, themis, aen, den, fairfield, den_fairfield, lopez]'
      RETURN
    endelse
  endcase
end
