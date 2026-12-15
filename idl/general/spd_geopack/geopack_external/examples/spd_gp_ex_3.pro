;+
; Procedure:
;     spd_gp_ex_3
;
; Purpose:
;     Convert a GSM position to GSE and compare its GSW coordinates for radial
;     solar wind and solar wind with a transverse velocity component.
;
; Source:
;     external/IDL_GEOPACK/examples/gp_ex_3.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/examples/spd_gp_ex_3.pro $
;-

pro spd_gp_ex_3

  ; Show geopack version installed
  spd_geopack_help
  ; Set time to 2007-03-23 00:00:00 UTC.

  year = 2007
  doy = 82
  hour = 0
  minute = 0
  sec = 0

  ; Example position in GSM coordinates, in Earth radii.

  startpos_gsm_x = 1.0773251061938103D
  startpos_gsm_y = 4.5740390469308823D
  startpos_gsm_z = 2.9926138096815640D

  ; Convert to GSE using the non-08 recalc and coordinate conversion
  spd_geopack_recalc, year, doy, hour, minute, sec, tilt = tilt
  spd_geopack_conv_coord,/from_gsm, /to_gse, startpos_gsm_x, startpos_gsm_y, startpos_gsm_z, xgse, ygse, zgse

  ;Now convert to GSW without specifying a solar wind velocity
  spd_geopack_recalc_08, year, doy, hour, minute, sec, tilt = tilt

  spd_geopack_conv_coord_08, /from_gse, /to_gsw, xgse, ygse, zgse, xgsw, ygsw, zgsw

  ; Now use a solar wind velocity with a Y component to see the effect of the aberration
  spd_geopack_recalc_08, year, doy, hour, minute, sec, tilt = tilt, vgse=[-400, 28.71, 0]

  spd_geopack_conv_coord_08, /from_gse, /to_gsw, xgse, ygse, zgse, xgsw_ab, ygsw_ab, zgsw_ab

  print, 'gsm:', startpos_gsm_x, startpos_gsm_y, startpos_gsm_z
  print, 'gse:', xgse, ygse, zgse
  print, 'gsw:', xgsw, ygsw, zgsw
  print, 'gsw_ab:', xgsw_ab, ygsw_ab, zgsw_ab

  ; calculate angle between gsw and gsw_ab

  dp = xgsw*xgsw_ab + ygsw*ygsw_ab + zgsw*zgsw_ab
  r1 = sqrt(total(xgsw*xgsw + ygsw*ygsw + zgsw*zgsw))
  r2 = sqrt(total(xgsw_ab*xgsw_ab + ygsw_ab*ygsw_ab + zgsw_ab*zgsw_ab))
  costheta = dp/(r1*r2)
  theta=acos(costheta)
  print, 'angular difference (deg): ', theta*180.0/!pi
end
