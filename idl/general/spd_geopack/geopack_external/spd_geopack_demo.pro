;+
; Procedure:
;     spd_geopack_demo
;
; Purpose:
;     Plot field lines traced from a range of colatitudes in two meridian planes.
;
; Source:
;     external/IDL_GEOPACK/geopack_demo.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/spd_geopack_demo.pro $
;-

pro spd_geopack_demo

  spd_geopack_recalc_08,2000,90

  plot,[-20,20],[-20,20],/nodata,/isotropic

  for i=5,85,5 do begin
    spd_geopack_sphcar_08,1,i,0,x,y,z,/degree,/to_rect
    spd_geopack_trace_08,x,y,z,1,0,xf,yf,zf,fline=fline,/noboundary
    oplot,fline[*,0],fline[*,2]

    spd_geopack_sphcar_08,1,i,180,x,y,z,/degree,/to_rect
    spd_geopack_trace_08,x,y,z,1,0,xf,yf,zf,fline=fline,/noboundary
    oplot,fline[*,0],fline[*,2]
  endfor

  return
end
